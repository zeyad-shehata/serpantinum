#ifndef WLR_USE_UNSTABLE
#define WLR_USE_UNSTABLE
#endif

#include <algorithm>
#include <any>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <format>
#include <linux/input-event-codes.h>
#include <map>
#include <memory>
#include <set>
#include <sstream>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/Workspace.hpp>
#include <hyprland/src/desktop/history/WindowHistoryTracker.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/devices/IKeyboard.hpp>
#include <hyprland/src/devices/IPointer.hpp>
#include <hyprland/src/helpers/Monitor.hpp>
#include <hyprland/src/managers/EventManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>
#include <xcb/xcb_icccm.h>

namespace {

HANDLE g_handle = nullptr;

SP<HOOK_CALLBACK_FN> g_mouseMoveCb;
SP<HOOK_CALLBACK_FN> g_mouseButtonCb;
SP<HOOK_CALLBACK_FN> g_mouseAxisCb;
SP<HOOK_CALLBACK_FN> g_keyPressCb;
SP<HOOK_CALLBACK_FN> g_closeWindowCb;
SP<HOOK_CALLBACK_FN> g_destroyWindowCb;
SP<HOOK_CALLBACK_FN> g_moveWindowCb;
SP<HOOK_CALLBACK_FN> g_changeFloatingCb;

// Exact uniform spacing matching Hyprland border_size = 2 and Quickshell overlay
constexpr double BORDER_SZ   = 2.0;
constexpr double GAP_OUT     = 8.0;
constexpr double GAP_IN      = 8.0;
constexpr double OUTER_INSET = GAP_OUT + BORDER_SZ;       // 10px
constexpr double INNER_STEP  = GAP_IN + (2.0 * BORDER_SZ); // 12px (8px visible gap between 2px borders)

struct SRect {
    double x = 0.0;
    double y = 0.0;
    double w = 0.0;
    double h = 0.0;
};

struct SZoneSpec {
    int col = 0;
    int row = 0;
    int cs  = 1;
    int rs  = 1;
};

struct SLayoutDef {
    std::string            id;
    std::string            name;
    int                    cols = 1;
    int                    rows = 1;
    std::vector<SZoneSpec> zones;
};

// Matches shell.qml layouts[] 1:1 (indices 0..7)
const std::vector<SLayoutDef>& getPresets() {
    static const std::vector<SLayoutDef> presets = {
        {"2", "2 Halves", 2, 1, {{0, 0, 1, 1}, {1, 0, 1, 1}}},
        {"3", "3 Columns", 3, 1, {{0, 0, 1, 1}, {1, 0, 1, 1}, {2, 0, 1, 1}}},
        {"3m", "Focus + 2", 2, 2, {{0, 0, 1, 2}, {1, 0, 1, 1}, {1, 1, 1, 1}}},
        {"4", "4 Grid (2×2)", 2, 2, {{0, 0, 1, 1}, {1, 0, 1, 1}, {0, 1, 1, 1}, {1, 1, 1, 1}}},
        {"6", "6 Grid (3×2)", 3, 2, {{0, 0, 1, 1}, {1, 0, 1, 1}, {2, 0, 1, 1}, {0, 1, 1, 1}, {1, 1, 1, 1}, {2, 1, 1, 1}}},
        {"8", "8 Grid (4×2)", 4, 2, {{0, 0, 1, 1}, {1, 0, 1, 1}, {2, 0, 1, 1}, {3, 0, 1, 1}, {0, 1, 1, 1}, {1, 1, 1, 1}, {2, 1, 1, 1}, {3, 1, 1, 1}}},
        {"9",
         "9 Grid (3×3)",
         3,
         3,
         {{0, 0, 1, 1}, {1, 0, 1, 1}, {2, 0, 1, 1}, {0, 1, 1, 1}, {1, 1, 1, 1}, {2, 1, 1, 1}, {0, 2, 1, 1}, {1, 2, 1, 1}, {2, 2, 1, 1}}},
        {"10",
         "10 Grid (5×2)",
         5,
         2,
         {{0, 0, 1, 1},
          {1, 0, 1, 1},
          {2, 0, 1, 1},
          {3, 0, 1, 1},
          {4, 0, 1, 1},
          {0, 1, 1, 1},
          {1, 1, 1, 1},
          {2, 1, 1, 1},
          {3, 1, 1, 1},
          {4, 1, 1, 1}}},
    };
    return presets;
}

int findPresetIndex(const std::string& rawId) {
    std::string id = rawId;
    std::transform(id.begin(), id.end(), id.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    const auto& presets = getPresets();
    for (size_t i = 0; i < presets.size(); ++i) {
        if (presets[i].id == id)
            return static_cast<int>(i);
    }
    return -1;
}

struct SDragState {
    uintptr_t                             pendingAddr = 0;
    Vector2D                              startPos{0.0, 0.0};
    bool                                  active     = false;
    bool                                  cancelled  = false;
    uintptr_t                             activeAddr = 0;
    Vector2D                              lastEmitPos{0.0, 0.0};
    uint32_t                              lastMods = 0;
    std::string                           lastMon;
    std::chrono::steady_clock::time_point lastEmitTime{};
    std::chrono::steady_clock::time_point lastCycleTime{};
};

struct SSnappedLock {
    PHLWINDOWREF                          window;
    WORKSPACEID                           wsId = WORKSPACE_INVALID;
    Vector2D                              pos{0.0, 0.0};
    Vector2D                              size{0.0, 0.0};
    Vector2D                              prevSizeBeforePlace{0.0, 0.0};
    std::chrono::steady_clock::time_point placedAt{};
    bool                                  reEnforceQueued = false;
    CHyprSignalListener                   sizeLimitsListener;
    CHyprSignalListener                   xdgCommitListener;
    CHyprSignalListener                   x11ConfigListener;
    CHyprSignalListener                   x11GeomListener;
};

struct SWorkspaceLayout {
    // Mode:
    // - presetMode == true: windows occupy specific slots in preset `layoutIdx` (0..7),
    //   allowing partial fills (e.g., 1 window in Left Half waiting for a 2nd window, or 3M Focus+2).
    // - presetMode == false: zero-hole row-based layout (`rows[r][c]`), where every row fills 100% width
    //   and all rows together fill 100% height!
    bool                                    presetMode = false;
    int                                     layoutIdx  = -1;
    std::map<int, uintptr_t>                presetSlots;
    std::vector<std::vector<uintptr_t>>     rows;
    bool                                    rebalanceQueued = false;
};

struct SMinimizedOrigin {
    WORKSPACEID wsId   = WORKSPACE_INVALID;
    size_t      rowIdx = 0;
    size_t      colIdx = 0;
};

SDragState                                          g_drag;
std::unordered_map<uintptr_t, SSnappedLock>         g_snappedLocks;
std::unordered_map<uintptr_t, double>               g_naturalMinW; // Observed client natural min width
std::unordered_map<WORKSPACEID, SWorkspaceLayout>   g_wsLayouts;
std::unordered_map<uintptr_t, SMinimizedOrigin>     g_minimizedOrigins;
bool                                                g_reconcileScheduled = false;
bool                                                g_inInternalApply    = false;

// Forward declarations
void scheduleReconcileAll();
void scheduleWorkspaceRebalance(WORKSPACEID wsId);
void applyWorkspaceLayout(WORKSPACEID wsId, uintptr_t focusAddr);
void broadcastWorkspaceState(WORKSPACEID wsId);

std::string formatAddr(uintptr_t addr) {
    return std::format("0x{:x}", addr);
}

std::string trimStr(std::string s) {
    while (!s.empty() && (s.front() == ' ' || s.front() == '\t' || s.front() == '\r' || s.front() == '\n'))
        s.erase(s.begin());
    while (!s.empty() && (s.back() == ' ' || s.back() == '\t' || s.back() == '\r' || s.back() == '\n'))
        s.pop_back();
    return s;
}

uintptr_t parseAddr(std::string s) {
    s = trimStr(s);
    if (s == "active" || s == "current") {
        if (auto fs = Desktop::focusState()) {
            if (auto w = fs->window())
                return reinterpret_cast<uintptr_t>(w.get());
        }
        return 0;
    }
    if (s.rfind("address:", 0) == 0)
        s = s.substr(8);
    if (s.rfind("0x", 0) == 0 || s.rfind("0X", 0) == 0)
        s = s.substr(2);
    if (s.empty())
        return 0;
    try {
        return static_cast<uintptr_t>(std::stoull(s, nullptr, 16));
    } catch (...) {
        return 0;
    }
}

PHLWINDOW findWindowByAddr(uintptr_t targetAddr) {
    if (!g_pCompositor || targetAddr == 0)
        return nullptr;
    for (const auto& w : g_pCompositor->m_windows) {
        if (w && reinterpret_cast<uintptr_t>(w.get()) == targetAddr)
            return w;
    }
    return nullptr;
}

bool isTileableWindowOnWorkspace(const PHLWINDOW& w, WORKSPACEID wsId) {
    if (!w || !w->m_isMapped || w->isHidden() || w->m_pinned || w->m_fadingOut)
        return false;
    if (w->isModal() || w->isX11OverrideRedirect())
        return false;
    if (!w->m_workspace || w->m_workspace->m_isSpecialWorkspace || w->m_workspace->m_id != wsId)
        return false;
    return true;
}

PHLMONITOR resolveMonitorForWorkspace(WORKSPACEID wsId) {
    if (!g_pCompositor)
        return nullptr;
    if (auto ws = g_pCompositor->getWorkspaceByID(wsId)) {
        if (auto mon = ws->m_monitor.lock())
            return mon;
    }
    if (auto fs = Desktop::focusState()) {
        if (auto mon = fs->monitor())
            return mon;
    }
    if (auto mon = g_pCompositor->getMonitorFromCursor())
        return mon;
    if (!g_pCompositor->m_monitors.empty())
        return g_pCompositor->m_monitors.front();
    return nullptr;
}

SRect computeUsableRect(const PHLMONITOR& mon) {
    if (!mon)
        return {10.0, 54.0, 1900.0, 1016.0};

    // Guard against Hyprland config reload temporarily zeroing dynamic layer-shell exclusive zones
    if (g_pHyprRenderer && mon->m_reservedArea.top() == 0.0 && mon->m_reservedArea.bottom() == 0.0 &&
        mon->m_reservedArea.left() == 0.0 && mon->m_reservedArea.right() == 0.0) {
        g_pHyprRenderer->arrangeLayersForMonitor(mon->m_id);
    }

    const double resL = mon->m_reservedArea.left();
    const double resT = mon->m_reservedArea.top();
    const double resR = mon->m_reservedArea.right();
    const double resB = mon->m_reservedArea.bottom();

    const double x = mon->m_position.x + resL + OUTER_INSET;
    const double y = mon->m_position.y + resT + OUTER_INSET;
    const double w = std::max(240.0, mon->m_size.x - resL - resR - (2.0 * OUTER_INSET));
    const double h = std::max(240.0, mon->m_size.y - resT - resB - (2.0 * OUTER_INSET));
    return {x, y, w, h};
}

SRect computePresetZoneRect(const SRect& usable, const SLayoutDef& lay, int zoneIdx) {
    if (zoneIdx < 0 || zoneIdx >= static_cast<int>(lay.zones.size()))
        return usable;

    const auto&  z     = lay.zones[zoneIdx];
    const double cellW = (usable.w - ((lay.cols - 1) * INNER_STEP)) / lay.cols;
    const double cellH = (usable.h - ((lay.rows - 1) * INNER_STEP)) / lay.rows;

    const double x1 = usable.x + std::round(z.col * (cellW + INNER_STEP));
    const double y1 = usable.y + std::round(z.row * (cellH + INNER_STEP));
    const double x2 = (z.col + z.cs >= lay.cols) ? (usable.x + usable.w) : (usable.x + std::round(((z.col + z.cs) * (cellW + INNER_STEP)) - INNER_STEP));
    const double y2 = (z.row + z.rs >= lay.rows) ? (usable.y + usable.h) : (usable.y + std::round(((z.row + z.rs) * (cellH + INNER_STEP)) - INNER_STEP));

    return {x1, y1, std::max(120.0, x2 - x1), std::max(120.0, y2 - y1)};
}

bool rectsOverlap(const SRect& a, const SRect& b) {
    return !(a.x + a.w <= b.x + 4.0 || b.x + b.w <= a.x + 4.0 || a.y + a.h <= b.y + 4.0 || b.y + b.h <= a.y + 4.0);
}

void recordNaturalMinWidth(const PHLWINDOW& win) {
    if (!win)
        return;
    const uintptr_t key = reinterpret_cast<uintptr_t>(win.get());
    double          w   = 0.0;

    if (auto xdg = win->m_xdgSurface.lock()) {
        if (auto top = xdg->m_toplevel.lock()) {
            w = std::max(w, top->m_current.minSize.x);
            w = std::max(w, top->m_pending.minSize.x);
        }
    }
    if (auto xw = win->m_xwaylandSurface.lock()) {
        if (xw->m_sizeHints && (xw->m_sizeHints->flags & XCB_ICCCM_SIZE_HINT_P_MIN_SIZE)) {
            w = std::max(w, static_cast<double>(xw->m_sizeHints->min_width));
        }
    }

    if (w >= 40.0 && w <= 640.0) {
        auto& cur = g_naturalMinW[key];
        if (w > cur)
            cur = w;
    }
}

double getKnownMinWidth(uintptr_t addr) {
    if (auto it = g_naturalMinW.find(addr); it != g_naturalMinW.end())
        return std::clamp(it->second, 0.0, 620.0);
    return 0.0;
}

// Compute exact integer widths for a row of `k` windows with total available content width `availW`.
// - If all windows fit within equal width `availW / k`, returns exact equal ruler widths!
// - If any window has a known natural minWidth > equal width (e.g., Brave 500px, Antigravity/VS Code 400px),
//   gives it its minWidth by borrowing slack from flexible neighbors in the same row (e.g., Kitty, Telegram, Files),
//   guaranteed sum(widths) == round(availW) to the exact pixel!
std::vector<double> computeRowWidths(const std::vector<uintptr_t>& rowAddrs, double availW) {
    const size_t k = rowAddrs.size();
    if (k == 0)
        return {};
    if (k == 1)
        return {std::round(availW)};

    const double eqW = availW / static_cast<double>(k);

    bool                anyExceedsEq = false;
    std::vector<double> reqMin(k, 0.0);
    for (size_t i = 0; i < k; ++i) {
        reqMin[i] = getKnownMinWidth(rowAddrs[i]);
        if (reqMin[i] > eqW + 2.0)
            anyExceedsEq = true;
    }

    std::vector<double> widths(k, eqW);
    if (anyExceedsEq) {
        // Safe floor so flexible windows stay readable while giving wider apps room to avoid clipping
        const double        safeFlexFloor = std::min(eqW, std::max(150.0, availW * 0.10));
        const double        maxPerWin     = std::min(620.0, availW * 0.48);
        std::vector<double> floors(k, 0.0);
        double              sumFloors = 0.0;
        for (size_t i = 0; i < k; ++i) {
            floors[i] = std::clamp(reqMin[i], safeFlexFloor, maxPerWin);
            sumFloors += floors[i];
        }

        if (sumFloors <= availW + 0.5) {
            widths            = floors;
            double surplus    = std::max(0.0, availW - sumFloors);
            // Water-fill surplus into the narrowest windows first so the row stays as balanced as possible
            for (int iter = 0; iter < 12 && surplus > 0.25; ++iter) {
                double minW = 1e18;
                for (double w : widths)
                    minW = std::min(minW, w);
                double nextLevel = 1e18;
                size_t countMin  = 0;
                for (double w : widths) {
                    if (w <= minW + 0.5)
                        countMin++;
                    else
                        nextLevel = std::min(nextLevel, w);
                }
                if (countMin == 0)
                    break;
                const double targetAdd = (nextLevel < 1e17) ? std::min(surplus / countMin, nextLevel - minW) : (surplus / countMin);
                if (targetAdd <= 0.01)
                    break;
                for (double& w : widths) {
                    if (w <= minW + 0.5) {
                        w += targetAdd;
                        surplus -= targetAdd;
                    }
                }
            }
        } else {
            // Even floors exceed availW (e.g. 5 Brave windows in 1 row): scale proportionally above safeFlexFloor
            const double minTotal = safeFlexFloor * k;
            const double extra    = std::max(0.0, availW - minTotal);
            double       extraReq = 0.0;
            for (size_t i = 0; i < k; ++i)
                extraReq += std::max(0.0, floors[i] - safeFlexFloor);
            for (size_t i = 0; i < k; ++i) {
                const double share = (extraReq > 1.0) ? (std::max(0.0, floors[i] - safeFlexFloor) / extraReq) : (1.0 / k);
                widths[i]          = safeFlexFloor + (extra * share);
            }
        }
    }

    // Exact integer rounding guaranteeing sum == round(availW)
    const int        targetTotal = static_cast<int>(std::lround(availW));
    std::vector<int> intW(k, 0);
    int              acc = 0;
    for (size_t i = 0; i < k; ++i) {
        intW[i] = std::max(120, static_cast<int>(std::floor(widths[i])));
        acc += intW[i];
    }
    int rem = targetTotal - acc;
    // Distribute fractional remainders cleanly
    std::vector<size_t> order(k);
    for (size_t i = 0; i < k; ++i)
        order[i] = i;
    std::sort(order.begin(), order.end(), [&](size_t a, size_t b) {
        return (widths[a] - std::floor(widths[a])) > (widths[b] - std::floor(widths[b]));
    });
    for (size_t idx = 0; rem > 0; ++idx) {
        intW[order[idx % k]]++;
        rem--;
    }
    for (size_t idx = 0; rem < 0; ++idx) {
        size_t i = order[(k - 1) - (idx % k)];
        if (intW[i] > 120) {
            intW[i]--;
            rem++;
        } else {
            break;
        }
    }

    std::vector<double> out(k);
    for (size_t i = 0; i < k; ++i)
        out[i] = static_cast<double>(intW[i]);
    return out;
}

void pruneExpiredLocks() {
    for (auto it = g_snappedLocks.begin(); it != g_snappedLocks.end();) {
        if (it->second.window.expired()) {
            g_naturalMinW.erase(it->first);
            it = g_snappedLocks.erase(it);
        } else {
            ++it;
        }
    }
}

void clearClientMinSize(const PHLWINDOW& win) {
    if (!win)
        return;

    recordNaturalMinWidth(win);

    if (auto xdg = win->m_xdgSurface.lock()) {
        if (auto top = xdg->m_toplevel.lock()) {
            top->m_current.minSize = {1.0, 1.0};
            top->m_pending.minSize = {1.0, 1.0};
        }
    }

    if (auto xw = win->m_xwaylandSurface.lock()) {
        if (xw->m_sizeHints) {
            xw->m_sizeHints->flags &= ~XCB_ICCCM_SIZE_HINT_P_MIN_SIZE;
            xw->m_sizeHints->min_width  = 1;
            xw->m_sizeHints->min_height = 1;
        }
    }
}

void applyExactFrame(const PHLWINDOW& win, const Vector2D& pos, const Vector2D& size) {
    if (!win || !win->m_isMapped)
        return;

    g_inInternalApply = true;

    clearClientMinSize(win);

    // Exit fullscreen cleanly if active
    if (win->isFullscreen() && g_pCompositor) {
        g_pCompositor->setWindowFullscreenInternal(win, FSMODE_NONE);
    }

    // Update last floating box BEFORE toggling float so Hyprland never flashes to a stale box
    win->m_lastFloatingPosition = pos;
    win->m_lastFloatingSize     = size;

    if (!win->m_isFloating) {
        const std::string addrStr = std::format("address:0x{:x}", reinterpret_cast<uintptr_t>(win.get()));
        HyprlandAPI::invokeHyprctlCommand("dispatch", "setfloating " + addrStr);
    }

    clearClientMinSize(win);

    win->m_position             = pos;
    win->m_size                 = size;
    win->m_lastFloatingPosition = pos;
    win->m_lastFloatingSize     = size;

    if (win->m_realPosition)
        *win->m_realPosition = pos;
    if (win->m_realSize)
        *win->m_realSize = size;

    win->sendWindowSize(true);
    win->updateWindowDecos();
    if (g_pHyprRenderer)
        g_pHyprRenderer->damageWindow(win, true);

    g_inInternalApply = false;
}

bool isUserInteractingWith(const PHLWINDOW& w) {
    if (!g_pInputManager || !w)
        return false;
    auto dragged = g_pInputManager->m_currentlyDraggedWindow.lock();
    return dragged == w;
}

void queueReEnforce(uintptr_t key, PHLWINDOWREF wRef) {
    auto it = g_snappedLocks.find(key);
    if (it == g_snappedLocks.end() || it->second.reEnforceQueued)
        return;
    it->second.reEnforceQueued = true;

    if (!g_pEventLoopManager)
        return;

    g_pEventLoopManager->doLater([wRef, key]() {
        auto it2 = g_snappedLocks.find(key);
        if (it2 == g_snappedLocks.end())
            return;
        it2->second.reEnforceQueued = false;

        auto locked = wRef.lock();
        if (!locked || !locked->m_isMapped || isUserInteractingWith(locked))
            return;

        applyExactFrame(locked, it2->second.pos, it2->second.size);
    });
}

void attachSnappedLock(const PHLWINDOW& win, const Vector2D& pos, const Vector2D& size, const Vector2D& prevSize) {
    if (!win)
        return;

    pruneExpiredLocks();
    const uintptr_t key = reinterpret_cast<uintptr_t>(win.get());
    g_snappedLocks.erase(key);

    SSnappedLock lock;
    lock.window              = win;
    lock.wsId                = win->m_workspace ? win->m_workspace->m_id : WORKSPACE_INVALID;
    lock.pos                 = pos;
    lock.size                = size;
    lock.prevSizeBeforePlace = prevSize;
    lock.placedAt            = std::chrono::steady_clock::now();

    PHLWINDOWREF wRef = win;

    if (auto xdg = win->m_xdgSurface.lock()) {
        if (auto top = xdg->m_toplevel.lock()) {
            lock.sizeLimitsListener = top->m_events.sizeLimitsChanged.listen([wRef, key]() {
                if (g_inInternalApply)
                    return;
                auto w = wRef.lock();
                if (!w || !w->m_isMapped || isUserInteractingWith(w))
                    return;
                auto it = g_snappedLocks.find(key);
                if (it == g_snappedLocks.end())
                    return;

                const double oldMin = getKnownMinWidth(key);
                clearClientMinSize(w);
                const double newMin = getKnownMinWidth(key);

                if (newMin > oldMin + 4.0 && newMin > it->second.size.x + 4.0 && it->second.wsId != WORKSPACE_INVALID) {
                    scheduleWorkspaceRebalance(it->second.wsId);
                } else {
                    queueReEnforce(key, wRef);
                }
            });
        }

        // Guard against commitWindow() clamping m_size/m_realSize AND detect true client buffer min-width!
        lock.xdgCommitListener = xdg->m_events.commit.listen([wRef, key]() {
            if (g_inInternalApply)
                return;
            auto w = wRef.lock();
            if (!w || !w->m_isMapped || isUserInteractingWith(w))
                return;
            auto it = g_snappedLocks.find(key);
            if (it == g_snappedLocks.end())
                return;

            // 1. If Hyprland's commitWindow() clamped m_size or m_position away from our locked frame, restore it!
            const double posDrift  = std::hypot(w->m_position.x - it->second.pos.x, w->m_position.y - it->second.pos.y);
            const double sizeDrift = std::hypot(w->m_size.x - it->second.size.x, w->m_size.y - it->second.size.y);
            if (posDrift > 1.5 || sizeDrift > 1.5) {
                clearClientMinSize(w);
                queueReEnforce(key, wRef);
            }

            // 2. Detect hardcoded client min-width (e.g. Brave 500px, Antigravity/VS Code 400px, Liner ~480px)
            //    ONLY after configure ack + settling window so stale in-flight buffers are never misread!
            const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
                                       std::chrono::steady_clock::now() - it->second.placedAt)
                                       .count();
            if (elapsedMs >= 180 && w->m_pendingSizeAcks.empty()) {
                double actualW = 0.0;
                if (auto xdgNow = w->m_xdgSurface.lock()) {
                    if (xdgNow->m_current.geometry.width > 1.0)
                        actualW = xdgNow->m_current.geometry.width;
                    else if (auto surf = xdgNow->m_surface.lock())
                        actualW = surf->m_current.size.x;
                }
                const bool notStalePrev = std::abs(actualW - it->second.prevSizeBeforePlace.x) > 4.0;
                if (actualW > it->second.size.x + 6.0 && actualW <= 620.0 && notStalePrev) {
                    const double oldMin = getKnownMinWidth(key);
                    if (actualW > oldMin + 4.0) {
                        g_naturalMinW[key] = actualW;
                        if (it->second.wsId != WORKSPACE_INVALID)
                            scheduleWorkspaceRebalance(it->second.wsId);
                    }
                }
            }
        });
    }

    if (auto xw = win->m_xwaylandSurface.lock()) {
        lock.x11ConfigListener = xw->m_events.configureRequest.listen([wRef, key](CBox) {
            if (g_inInternalApply)
                return;
            auto w = wRef.lock();
            if (!w || !w->m_isMapped || isUserInteractingWith(w))
                return;
            if (!g_snappedLocks.contains(key))
                return;
            clearClientMinSize(w);
            queueReEnforce(key, wRef);
        });
        lock.x11GeomListener = xw->m_events.setGeometry.listen([wRef, key]() {
            if (g_inInternalApply)
                return;
            auto w = wRef.lock();
            if (!w || !w->m_isMapped || isUserInteractingWith(w))
                return;
            auto it = g_snappedLocks.find(key);
            if (it == g_snappedLocks.end())
                return;
            const double sizeDrift = std::hypot(w->m_size.x - it->second.size.x, w->m_size.y - it->second.size.y);
            if (sizeDrift > 1.5) {
                clearClientMinSize(w);
                queueReEnforce(key, wRef);
            }
        });
    }

    g_snappedLocks.emplace(key, std::move(lock));
}

void placeAndLock(const PHLWINDOW& win, const SRect& r, bool shouldFocus) {
    if (!win || !win->m_isMapped)
        return;

    const Vector2D prevSize = win->m_size;
    const Vector2D pos{std::round(r.x), std::round(r.y)};
    const Vector2D sz{std::max(120.0, std::round(r.w)), std::max(120.0, std::round(r.h))};

    applyExactFrame(win, pos, sz);
    attachSnappedLock(win, pos, sz, prevSize);

    if (shouldFocus) {
        const std::string addrStr = std::format("address:0x{:x}", reinterpret_cast<uintptr_t>(win.get()));
        HyprlandAPI::invokeHyprctlCommand("dispatch", "focuswindow " + addrStr);
        HyprlandAPI::invokeHyprctlCommand("dispatch", "alterzorder top," + addrStr);
    }
}

void unlockWindow(uintptr_t addr) {
    if (addr == 0)
        return;
    g_snappedLocks.erase(addr);
}

void postEvent(const std::string& name, const std::string& payload) {
    if (!g_pEventManager)
        return;
    g_pEventManager->postEvent(SHyprIPCEvent{name, payload});
}

void postSnapEvent(const std::string& payload) {
    postEvent("snapdrag", payload);
}

void postToast(const std::string& msg) {
    postEvent("snaptoast", msg);
}

// =============================================================================
// Workspace Layout & Zero-Hole Auto-Reflow Engine
// =============================================================================

// Convert a preset layout's occupied slots into clean ordered rows (for zero-hole reflow!)
std::vector<std::vector<uintptr_t>> extractRowsFromPreset(int layoutIdx, const std::map<int, uintptr_t>& slots) {
    const auto& presets = getPresets();
    if (layoutIdx < 0 || layoutIdx >= static_cast<int>(presets.size()))
        return {};
    const auto& lay = presets[layoutIdx];

    // Special case: 3M (Focus+2) -> slot 0 is Left, slots 1 & 2 are Right-Top & Right-Bottom
    if (layoutIdx == 2) {
        std::vector<uintptr_t> alive;
        for (int zi = 0; zi < 3; ++zi) {
            if (auto it = slots.find(zi); it != slots.end())
                alive.push_back(it->second);
        }
        if (alive.empty())
            return {};
        return {alive};
    }

    std::vector<std::vector<std::pair<int, uintptr_t>>> byRow(lay.rows);
    for (const auto& [zi, addr] : slots) {
        if (zi < 0 || zi >= static_cast<int>(lay.zones.size()))
            continue;
        const auto& z = lay.zones[zi];
        if (z.row >= 0 && z.row < lay.rows)
            byRow[z.row].push_back({z.col, addr});
    }

    std::vector<std::vector<uintptr_t>> rows;
    for (auto& r : byRow) {
        if (r.empty())
            continue;
        std::sort(r.begin(), r.end(), [](const auto& a, const auto& b) { return a.first < b.first; });
        std::vector<uintptr_t> addrs;
        addrs.reserve(r.size());
        for (const auto& [col, addr] : r)
            addrs.push_back(addr);
        rows.push_back(std::move(addrs));
    }
    return rows;
}

// Detect if a row layout exactly matches one of the named grid presets (for UI badges!)
int detectMatchingPreset(const std::vector<std::vector<uintptr_t>>& rows) {
    if (rows.size() == 1) {
        if (rows[0].size() == 2) return 0; // "2"
        if (rows[0].size() == 3) return 1; // "3"
    } else if (rows.size() == 2) {
        if (rows[0].size() == 2 && rows[1].size() == 2) return 3; // "4"
        if (rows[0].size() == 3 && rows[1].size() == 3) return 4; // "6"
        if (rows[0].size() == 4 && rows[1].size() == 4) return 5; // "8"
        if (rows[0].size() == 5 && rows[1].size() == 5) return 7; // "10"
    } else if (rows.size() == 3) {
        if (rows[0].size() == 3 && rows[1].size() == 3 && rows[2].size() == 3) return 6; // "9"
    }
    return -1;
}

std::vector<uintptr_t> collectTrackedAddrs(const SWorkspaceLayout& st) {
    std::vector<uintptr_t>        out;
    std::unordered_set<uintptr_t> seen;
    if (st.presetMode) {
        for (const auto& [zi, a] : st.presetSlots) {
            if (seen.insert(a).second)
                out.push_back(a);
        }
    } else {
        for (const auto& row : st.rows) {
            for (uintptr_t a : row) {
                if (seen.insert(a).second)
                    out.push_back(a);
            }
        }
    }
    return out;
}

void syncPresetMetadataFromRows(SWorkspaceLayout& st) {
    const int matched = detectMatchingPreset(st.rows);
    st.layoutIdx      = matched;
    st.presetSlots.clear();
    if (matched >= 0) {
        int zi = 0;
        for (const auto& row : st.rows) {
            for (uintptr_t a : row) {
                st.presetSlots[zi++] = a;
            }
        }
    }
}

void broadcastWorkspaceState(WORKSPACEID wsId) {
    auto it = g_wsLayouts.find(wsId);
    if (it == g_wsLayouts.end()) {
        postEvent("snapstate", std::format("{}|-1|", wsId));
        return;
    }

    const auto& st = it->second;
    std::string slotPairs;
    if (st.layoutIdx >= 0 && !st.presetSlots.empty()) {
        bool first = true;
        for (const auto& [zi, addr] : st.presetSlots) {
            if (!first)
                slotPairs += ",";
            first = false;
            slotPairs += std::format("{}:{}", zi, formatAddr(addr));
        }
    }
    postEvent("snapstate", std::format("{}|{}|{}", wsId, st.layoutIdx, slotPairs));
}

void applyWorkspaceLayout(WORKSPACEID wsId, uintptr_t focusAddr) {
    auto it = g_wsLayouts.find(wsId);
    if (it == g_wsLayouts.end()) {
        broadcastWorkspaceState(wsId);
        return;
    }

    auto&      st     = it->second;
    auto       mon    = resolveMonitorForWorkspace(wsId);
    const auto usable = computeUsableRect(mon);

    // Record natural min widths for every tracked window BEFORE computing geometry
    for (uintptr_t a : collectTrackedAddrs(st)) {
        if (auto w = findWindowByAddr(a))
            recordNaturalMinWidth(w);
    }

    std::vector<std::pair<PHLWINDOW, SRect>> placements;

    if (st.presetMode && st.layoutIdx >= 0 && st.layoutIdx < static_cast<int>(getPresets().size())) {
        const auto& lay = getPresets()[st.layoutIdx];

        // Check if this is a full grid row (not 3M) where every column in a row is occupied ->
        // use min-width-aware row balancing so apps never clip!
        if (st.layoutIdx != 2) {
            std::vector<std::vector<std::pair<int, uintptr_t>>> byRow(lay.rows);
            for (const auto& [zi, addr] : st.presetSlots) {
                if (zi < 0 || zi >= static_cast<int>(lay.zones.size()))
                    continue;
                const auto& z = lay.zones[zi];
                if (z.row >= 0 && z.row < lay.rows)
                    byRow[z.row].push_back({z.col, addr});
            }

            const double cellH = (usable.h - ((lay.rows - 1) * INNER_STEP)) / lay.rows;
            for (int r = 0; r < lay.rows; ++r) {
                if (byRow[r].empty())
                    continue;
                std::sort(byRow[r].begin(), byRow[r].end(), [](const auto& a, const auto& b) { return a.first < b.first; });

                const double y1 = usable.y + std::round(r * (cellH + INNER_STEP));
                const double y2 = (r + 1 >= lay.rows) ? (usable.y + usable.h) : (usable.y + std::round(((r + 1) * (cellH + INNER_STEP)) - INNER_STEP));
                const double rh = std::max(120.0, y2 - y1);

                if (static_cast<int>(byRow[r].size()) == lay.cols) {
                    // Full row occupied -> use min-width-aware water-filling!
                    std::vector<uintptr_t> rowAddrs;
                    rowAddrs.reserve(byRow[r].size());
                    for (const auto& [c, a] : byRow[r])
                        rowAddrs.push_back(a);

                    const double availW = usable.w - ((lay.cols - 1) * INNER_STEP);
                    const auto   widths = computeRowWidths(rowAddrs, availW);
                    double       curX   = usable.x;
                    for (size_t i = 0; i < rowAddrs.size(); ++i) {
                        if (auto w = findWindowByAddr(rowAddrs[i]); isTileableWindowOnWorkspace(w, wsId)) {
                            placements.push_back({w, {curX, y1, widths[i], rh}});
                        }
                        curX += widths[i] + INNER_STEP;
                    }
                } else {
                    // Partial row (user placed window into specific zone waiting to fill others)
                    for (const auto& [col, addr] : byRow[r]) {
                        int zi = (r * lay.cols) + col;
                        if (auto w = findWindowByAddr(addr); isTileableWindowOnWorkspace(w, wsId)) {
                            placements.push_back({w, computePresetZoneRect(usable, lay, zi)});
                        }
                    }
                }
            }
        } else {
            // 3M Focus+2 preset
            for (const auto& [zi, addr] : st.presetSlots) {
                if (auto w = findWindowByAddr(addr); isTileableWindowOnWorkspace(w, wsId)) {
                    placements.push_back({w, computePresetZoneRect(usable, lay, zi)});
                }
            }
        }
    } else {
        // Zero-hole row layout: every row fills 100% width and all rows fill 100% height!
        const int numRows = static_cast<int>(st.rows.size());
        if (numRows > 0) {
            const double cellH = (usable.h - ((numRows - 1) * INNER_STEP)) / numRows;
            for (int r = 0; r < numRows; ++r) {
                const auto& rowAddrs = st.rows[r];
                if (rowAddrs.empty())
                    continue;

                const double y1     = usable.y + std::round(r * (cellH + INNER_STEP));
                const double y2     = (r + 1 >= numRows) ? (usable.y + usable.h) : (usable.y + std::round(((r + 1) * (cellH + INNER_STEP)) - INNER_STEP));
                const double rh     = std::max(120.0, y2 - y1);
                const double availW = usable.w - ((static_cast<double>(rowAddrs.size()) - 1.0) * INNER_STEP);
                const auto   widths = computeRowWidths(rowAddrs, availW);

                double curX = usable.x;
                for (size_t c = 0; c < rowAddrs.size(); ++c) {
                    if (auto w = findWindowByAddr(rowAddrs[c]); isTileableWindowOnWorkspace(w, wsId)) {
                        placements.push_back({w, {curX, y1, widths[c], rh}});
                    }
                    curX += widths[c] + INNER_STEP;
                }
            }
        }
    }

    // Place non-focused windows first, then focused window on top!
    PHLWINDOW focusedWin = nullptr;
    SRect     focusedRect{};
    for (const auto& [w, r] : placements) {
        if (focusAddr != 0 && reinterpret_cast<uintptr_t>(w.get()) == focusAddr) {
            focusedWin  = w;
            focusedRect = r;
            continue;
        }
        placeAndLock(w, r, false);
    }
    if (focusedWin) {
        placeAndLock(focusedWin, focusedRect, true);
    }

    broadcastWorkspaceState(wsId);
}

void scheduleWorkspaceRebalance(WORKSPACEID wsId) {
    auto it = g_wsLayouts.find(wsId);
    if (it == g_wsLayouts.end() || it->second.rebalanceQueued)
        return;
    it->second.rebalanceQueued = true;

    if (!g_pEventLoopManager)
        return;

    g_pEventLoopManager->doLater([wsId]() {
        auto it2 = g_wsLayouts.find(wsId);
        if (it2 == g_wsLayouts.end())
            return;
        it2->second.rebalanceQueued = false;

        // Only re-apply if the computed geometry actually changes by >= 2px for at least one window!
        auto&      st     = it2->second;
        auto       mon    = resolveMonitorForWorkspace(wsId);
        const auto usable = computeUsableRect(mon);

        bool needsChange = false;
        auto checkRow    = [&](const std::vector<uintptr_t>& rowAddrs) {
            if (rowAddrs.size() < 2)
                return;
            const double availW = usable.w - ((static_cast<double>(rowAddrs.size()) - 1.0) * INNER_STEP);
            const auto   widths = computeRowWidths(rowAddrs, availW);
            for (size_t i = 0; i < rowAddrs.size(); ++i) {
                if (auto lit = g_snappedLocks.find(rowAddrs[i]); lit != g_snappedLocks.end()) {
                    if (std::abs(lit->second.size.x - widths[i]) >= 2.0) {
                        needsChange = true;
                        return;
                    }
                }
            }
        };

        if (st.presetMode && st.layoutIdx >= 0 && st.layoutIdx != 2 && st.layoutIdx < static_cast<int>(getPresets().size())) {
            const auto&                                         lay = getPresets()[st.layoutIdx];
            std::vector<std::vector<std::pair<int, uintptr_t>>> byRow(lay.rows);
            for (const auto& [zi, addr] : st.presetSlots) {
                if (zi >= 0 && zi < static_cast<int>(lay.zones.size()))
                    byRow[lay.zones[zi].row].push_back({lay.zones[zi].col, addr});
            }
            for (int r = 0; r < lay.rows; ++r) {
                if (static_cast<int>(byRow[r].size()) == lay.cols) {
                    std::sort(byRow[r].begin(), byRow[r].end(), [](const auto& a, const auto& b) { return a.first < b.first; });
                    std::vector<uintptr_t> rowAddrs;
                    for (const auto& [c, a] : byRow[r])
                        rowAddrs.push_back(a);
                    checkRow(rowAddrs);
                }
            }
        } else if (!st.presetMode) {
            for (const auto& row : st.rows)
                checkRow(row);
        }

        if (needsChange) {
            applyWorkspaceLayout(wsId, 0);
        }
    });
}

// Removes a window from a workspace's layout and IMMEDIATELY reflows remaining windows to fill its space!
void removeAndReflowWorkspace(WORKSPACEID wsId, const std::unordered_set<uintptr_t>& removedSet) {
    auto it = g_wsLayouts.find(wsId);
    if (it == g_wsLayouts.end())
        return;

    auto& st = it->second;

    // Build remaining live row structure with ZERO empty holes!
    std::vector<std::vector<uintptr_t>> nextRows;
    if (st.presetMode) {
        // Check if 3M had 3 windows and now has 2 -> cleanly becomes 2 Halves!
        std::map<int, uintptr_t> surviving;
        for (const auto& [zi, addr] : st.presetSlots) {
            if (removedSet.contains(addr))
                continue;
            if (auto w = findWindowByAddr(addr); isTileableWindowOnWorkspace(w, wsId))
                surviving[zi] = addr;
        }
        nextRows = extractRowsFromPreset(st.layoutIdx, surviving);
    } else {
        for (const auto& row : st.rows) {
            std::vector<uintptr_t> cleanRow;
            for (uintptr_t addr : row) {
                if (removedSet.contains(addr))
                    continue;
                if (auto w = findWindowByAddr(addr); isTileableWindowOnWorkspace(w, wsId))
                    cleanRow.push_back(addr);
            }
            if (!cleanRow.empty())
                nextRows.push_back(std::move(cleanRow));
        }
    }

    size_t totalAlive = 0;
    for (const auto& r : nextRows)
        totalAlive += r.size();

    if (totalAlive == 0) {
        g_wsLayouts.erase(it);
        broadcastWorkspaceState(wsId);
        return;
    }

    // Switch cleanly into zero-hole row layout so remaining windows IMMEDIATELY expand to fill 100% of screen!
    st.presetMode = false;
    st.rows       = std::move(nextRows);
    syncPresetMetadataFromRows(st);
    applyWorkspaceLayout(wsId, 0);
}

// Reconcile ALL tracked workspaces against live compositor state:
// - Detects closed, destroyed, minimized (special:minimized), moved-to-other-workspace, or un-floated windows!
// - Remembers minimized origin so restoring a minimized window reinserts it cleanly without overlap!
void reconcileAllWorkspaces() {
    g_reconcileScheduled = false;
    pruneExpiredLocks();

    std::vector<WORKSPACEID> wsIds;
    wsIds.reserve(g_wsLayouts.size());
    for (const auto& [wsId, _] : g_wsLayouts)
        wsIds.push_back(wsId);

    // 1. Check if any tracked window left its workspace -> record minimized origin if minimized & reflow!
    for (WORKSPACEID wsId : wsIds) {
        auto it = g_wsLayouts.find(wsId);
        if (it == g_wsLayouts.end())
            continue;

        auto&                         st = it->second;
        std::unordered_set<uintptr_t> gone;

        // Build row/col map before removing so we can remember exact minimized slot
        std::vector<std::vector<uintptr_t>> curRows = st.presetMode ? extractRowsFromPreset(st.layoutIdx, st.presetSlots) : st.rows;

        for (size_t r = 0; r < curRows.size(); ++r) {
            for (size_t c = 0; c < curRows[r].size(); ++c) {
                const uintptr_t addr = curRows[r][c];
                auto            w    = findWindowByAddr(addr);
                if (!isTileableWindowOnWorkspace(w, wsId)) {
                    gone.insert(addr);
                    unlockWindow(addr);

                    // If moved to special:minimized, remember origin so Super+Shift+H restores it seamlessly!
                    if (w && w->m_isMapped && w->m_workspace && w->m_workspace->m_name == "special:minimized") {
                        g_minimizedOrigins[addr] = {wsId, r, c};
                    }
                }
            }
        }

        if (!gone.empty()) {
            removeAndReflowWorkspace(wsId, gone);
        }
    }

    // 2. Check if any previously-snapped minimized window was just restored back onto its tracked workspace!
    for (auto mit = g_minimizedOrigins.begin(); mit != g_minimizedOrigins.end();) {
        const uintptr_t addr   = mit->first;
        const auto      origin = mit->second;
        auto            w      = findWindowByAddr(addr);
        if (!w || !w->m_isMapped) {
            mit = g_minimizedOrigins.erase(mit);
            continue;
        }
        if (w->m_workspace && w->m_workspace->m_name == "special:minimized") {
            ++mit;
            continue;
        }

        // Window left special:minimized!
        const WORKSPACEID destWs = w->m_workspace ? w->m_workspace->m_id : WORKSPACE_INVALID;
        mit                      = g_minimizedOrigins.erase(mit);

        if (destWs == origin.wsId && isTileableWindowOnWorkspace(w, destWs)) {
            auto wsIt = g_wsLayouts.find(destWs);
            if (wsIt != g_wsLayouts.end()) {
                auto& st = wsIt->second;
                // Make sure not already tracked
                bool alreadyIn = false;
                for (uintptr_t a : collectTrackedAddrs(st)) {
                    if (a == addr)
                        alreadyIn = true;
                }
                if (!alreadyIn) {
                    if (st.presetMode) {
                        st.rows       = extractRowsFromPreset(st.layoutIdx, st.presetSlots);
                        st.presetMode = false;
                    }
                    if (st.rows.empty()) {
                        st.rows.push_back({addr});
                    } else {
                        const size_t rIdx = std::min(origin.rowIdx, st.rows.size() - 1);
                        const size_t cIdx = std::min(origin.colIdx, st.rows[rIdx].size());
                        st.rows[rIdx].insert(st.rows[rIdx].begin() + static_cast<std::ptrdiff_t>(cIdx), addr);
                    }
                    syncPresetMetadataFromRows(st);
                    applyWorkspaceLayout(destWs, addr);
                }
            }
        }
    }
}

void scheduleReconcileAll() {
    if (g_reconcileScheduled || !g_pEventLoopManager)
        return;
    g_reconcileScheduled = true;
    g_pEventLoopManager->doLater([]() { reconcileAllWorkspaces(); });
}

// =============================================================================
// Smart Snap & Auto-Tile Operations
// =============================================================================

std::vector<PHLWINDOW> getLiveWindowsOnWorkspace(WORKSPACEID wsId) {
    std::vector<PHLWINDOW> out;
    if (!g_pCompositor)
        return out;

    // Order by focus history (newest first!)
    std::unordered_map<uintptr_t, size_t> focusRank;
    if (auto ws = g_pCompositor->getWorkspaceByID(wsId)) {
        if (auto tracker = Desktop::History::windowTracker()) {
            auto hist = tracker->historyForWorkspace(ws);
            // hist.back() is newest -> rank 0
            for (size_t i = 0; i < hist.size(); ++i) {
                if (auto w = hist[hist.size() - 1 - i].lock()) {
                    focusRank[reinterpret_cast<uintptr_t>(w.get())] = i;
                }
            }
        }
    }

    for (const auto& w : g_pCompositor->m_windows) {
        if (isTileableWindowOnWorkspace(w, wsId))
            out.push_back(w);
    }

    std::sort(out.begin(), out.end(), [&](const PHLWINDOW& a, const PHLWINDOW& b) {
        const uintptr_t ka = reinterpret_cast<uintptr_t>(a.get());
        const uintptr_t kb = reinterpret_cast<uintptr_t>(b.get());
        const size_t    ra = focusRank.contains(ka) ? focusRank[ka] : 999999;
        const size_t    rb = focusRank.contains(kb) ? focusRank[kb] : 999999;
        return ra < rb;
    });
    return out;
}

int findNearestFreeZone(const SRect& usable, const SLayoutDef& lay, const std::map<int, uintptr_t>& occupied, const PHLWINDOW& win) {
    int    bestIdx  = -1;
    double bestDist = 1e30;
    const double wx = win ? (win->m_position.x + (win->m_size.x * 0.5)) : (usable.x + usable.w * 0.5);
    const double wy = win ? (win->m_position.y + (win->m_size.y * 0.5)) : (usable.y + usable.h * 0.5);

    for (int i = 0; i < static_cast<int>(lay.zones.size()); ++i) {
        if (occupied.contains(i))
            continue;
        const auto   r  = computePresetZoneRect(usable, lay, i);
        const double dx = wx - (r.x + r.w * 0.5);
        const double dy = wy - (r.y + r.h * 0.5);
        const double d  = (dx * dx) + (dy * dy);
        if (d < bestDist) {
            bestDist = d;
            bestIdx  = i;
        }
    }
    return bestIdx;
}

void snapWindowSmart(const PHLWINDOW& targetWin, int layoutIdx, int zoneIdx, bool announce) {
    if (!targetWin || !targetWin->m_isMapped || !targetWin->m_workspace || targetWin->m_workspace->m_isSpecialWorkspace)
        return;

    const auto& presets = getPresets();
    if (layoutIdx < 0 || layoutIdx >= static_cast<int>(presets.size()))
        return;
    const auto& lay = presets[layoutIdx];
    if (zoneIdx < 0 || zoneIdx >= static_cast<int>(lay.zones.size()))
        return;

    const WORKSPACEID wsId       = targetWin->m_workspace->m_id;
    const uintptr_t   targetAddr = reinterpret_cast<uintptr_t>(targetWin.get());
    auto              mon        = resolveMonitorForWorkspace(wsId);
    const auto        usable     = computeUsableRect(mon);
    const auto        liveWins   = getLiveWindowsOnWorkspace(wsId);

    std::unordered_map<uintptr_t, PHLWINDOW> winByAddr;
    for (const auto& w : liveWins)
        winByAddr[reinterpret_cast<uintptr_t>(w.get())] = w;

    // Remove from any OTHER workspace if it had an old entry
    for (auto& [otherWs, otherSt] : g_wsLayouts) {
        if (otherWs == wsId)
            continue;
        for (auto sit = otherSt.presetSlots.begin(); sit != otherSt.presetSlots.end();) {
            if (sit->second == targetAddr)
                sit = otherSt.presetSlots.erase(sit);
            else
                ++sit;
        }
        for (auto& row : otherSt.rows) {
            row.erase(std::remove(row.begin(), row.end(), targetAddr), row.end());
        }
    }

    auto&                    st        = g_wsLayouts[wsId];
    const bool               samePreset = (st.layoutIdx == layoutIdx && !st.presetSlots.empty());
    std::map<int, uintptr_t> prevSlots  = st.presetSlots;
    std::vector<uintptr_t>   prevTracked = collectTrackedAddrs(st);

    std::map<int, uintptr_t>      newSlots;
    std::unordered_set<uintptr_t> placed;
    newSlots[zoneIdx] = targetAddr;
    placed.insert(targetAddr);

    const SRect targetRect = computePresetZoneRect(usable, lay, zoneIdx);

    if (samePreset) {
        int oldZoneOfTarget = -1;
        for (const auto& [zi, a] : prevSlots) {
            if (a == targetAddr) {
                oldZoneOfTarget = zi;
            } else if (zi != zoneIdx && winByAddr.contains(a)) {
                newSlots[zi] = a;
                placed.insert(a);
            }
        }

        if (auto dit = prevSlots.find(zoneIdx); dit != prevSlots.end() && dit->second != targetAddr && winByAddr.contains(dit->second)) {
            const uintptr_t displaced = dit->second;
            if (oldZoneOfTarget >= 0 && oldZoneOfTarget != zoneIdx && !newSlots.contains(oldZoneOfTarget)) {
                // Clean SWAP!
                newSlots[oldZoneOfTarget] = displaced;
                placed.insert(displaced);
            } else {
                const int freeZone = findNearestFreeZone(usable, lay, newSlots, winByAddr[displaced]);
                if (freeZone >= 0) {
                    newSlots[freeZone] = displaced;
                    placed.insert(displaced);
                }
            }
        }

        // Move any overlapping untracked window into a free zone so ZERO overlap occurs!
        for (const auto& w : liveWins) {
            const uintptr_t a = reinterpret_cast<uintptr_t>(w.get());
            if (placed.contains(a))
                continue;
            const SRect wr{w->m_position.x, w->m_position.y, w->m_size.x, w->m_size.y};
            if (rectsOverlap(wr, targetRect)) {
                const int freeZone = findNearestFreeZone(usable, lay, newSlots, w);
                if (freeZone >= 0) {
                    newSlots[freeZone] = a;
                    placed.insert(a);
                }
            }
        }
    } else {
        // Switching to a NEW layout (or first snap on this workspace):
        // Refit all previously snapped windows AND any large/overlapping windows cleanly!
        std::vector<PHLWINDOW>        candidates;
        std::unordered_set<uintptr_t> seenCand;

        for (uintptr_t a : prevTracked) {
            if (a != targetAddr && winByAddr.contains(a) && seenCand.insert(a).second)
                candidates.push_back(winByAddr[a]);
        }
        for (const auto& w : liveWins) {
            const uintptr_t a = reinterpret_cast<uintptr_t>(w.get());
            if (a == targetAddr || seenCand.contains(a))
                continue;
            const SRect wr{w->m_position.x, w->m_position.y, w->m_size.x, w->m_size.y};
            if (rectsOverlap(wr, targetRect) || w->m_size.x >= usable.w * 0.45) {
                seenCand.insert(a);
                candidates.push_back(w);
            }
        }

        // Preserve natural left-to-right, top-to-bottom spatial order
        std::sort(candidates.begin(), candidates.end(), [](const PHLWINDOW& a, const PHLWINDOW& b) {
            const double acy = a->m_position.y + a->m_size.y * 0.5;
            const double bcy = b->m_position.y + b->m_size.y * 0.5;
            if (std::abs(acy - bcy) > 140.0)
                return acy < bcy;
            return (a->m_position.x + a->m_size.x * 0.5) < (b->m_position.x + b->m_size.x * 0.5);
        });

        for (const auto& w : candidates) {
            const int freeZone = findNearestFreeZone(usable, lay, newSlots, w);
            if (freeZone >= 0) {
                const uintptr_t a = reinterpret_cast<uintptr_t>(w.get());
                newSlots[freeZone] = a;
                placed.insert(a);
            }
        }
    }

    st.presetMode  = true;
    st.layoutIdx   = layoutIdx;
    st.presetSlots = std::move(newSlots);
    st.rows        = extractRowsFromPreset(layoutIdx, st.presetSlots);

    applyWorkspaceLayout(wsId, targetAddr);

    if (announce) {
        postToast(std::format("Snapped → {} Zone {}", lay.name, zoneIdx + 1));
    }
}

void autoTileWorkspace(bool forcePreset, int forcedLayoutIdx) {
    if (!g_pCompositor)
        return;

    auto mon = resolveMonitorForWorkspace(WORKSPACE_INVALID);
    if (!mon || !mon->m_activeWorkspace || mon->m_activeWorkspace->m_isSpecialWorkspace)
        return;

    const WORKSPACEID wsId = mon->m_activeWorkspace->m_id;
    auto              wins = getLiveWindowsOnWorkspace(wsId);
    if (wins.empty()) {
        postToast("No open windows on this workspace");
        return;
    }

    const size_t n = wins.size();
    auto&        st = g_wsLayouts[wsId];
    st.presetSlots.clear();
    st.rows.clear();

    const uintptr_t topFocus = reinterpret_cast<uintptr_t>(wins[0].get());

    if (n == 1) {
        st.presetMode = false;
        st.layoutIdx  = -1;
        st.rows       = {{topFocus}};
        applyWorkspaceLayout(wsId, topFocus);
        postToast("Fitted 1 window to full usable screen");
        return;
    }

    if (forcePreset && forcedLayoutIdx >= 0 && forcedLayoutIdx < static_cast<int>(getPresets().size())) {
        const auto& lay   = getPresets()[forcedLayoutIdx];
        const size_t cnt  = std::min(n, lay.zones.size());
        if (forcedLayoutIdx == 2 && cnt == 3) {
            // 3M Focus+2 exact preset
            st.presetMode = true;
            st.layoutIdx  = 2;
            for (size_t i = 0; i < cnt; ++i)
                st.presetSlots[static_cast<int>(i)] = reinterpret_cast<uintptr_t>(wins[i].get());
            st.rows = extractRowsFromPreset(2, st.presetSlots);
            applyWorkspaceLayout(wsId, topFocus);
            postToast(std::format("Tiled 3 apps → {}", lay.name));
            return;
        }
        // Pack into preset rows WITHOUT leaving empty holes on underfilled rows!
        std::vector<std::vector<uintptr_t>> rows;
        size_t                              idx = 0;
        for (int r = 0; r < lay.rows && idx < cnt; ++r) {
            std::vector<uintptr_t> row;
            for (int c = 0; c < lay.cols && idx < cnt; ++c) {
                row.push_back(reinterpret_cast<uintptr_t>(wins[idx++].get()));
            }
            if (!row.empty())
                rows.push_back(std::move(row));
        }
        st.presetMode = false;
        st.rows       = std::move(rows);
        syncPresetMetadataFromRows(st);
        applyWorkspaceLayout(wsId, topFocus);
        postToast(std::format("Tiled {} apps → {}", cnt, lay.name));
        return;
    }

    // Smart Zero-Hole Auto-Tile for ANY window count N (2..12+):
    // 2 -> [2]
    // 3 -> [3]
    // 4 -> [2, 2]
    // 5 -> [3, 2]  (NO empty hole!)
    // 6 -> [3, 3]
    // 7 -> [4, 3]  (NO empty hole!)
    // 8 -> [4, 4]
    // 9 -> [3, 3, 3]
    // 10 -> [5, 5] (min-width-aware balanced!)
    // 11+ -> balanced rows with zero empty holes!
    std::vector<size_t> rowCounts;
    if (n == 2) rowCounts = {2};
    else if (n == 3) rowCounts = {3};
    else if (n == 4) rowCounts = {2, 2};
    else if (n == 5) rowCounts = {3, 2};
    else if (n == 6) rowCounts = {3, 3};
    else if (n == 7) rowCounts = {4, 3};
    else if (n == 8) rowCounts = {4, 4};
    else if (n == 9) rowCounts = {3, 3, 3};
    else if (n == 10) rowCounts = {5, 5};
    else {
        const size_t numRows = std::max<size_t>(2, static_cast<size_t>(std::ceil(std::sqrt(static_cast<double>(n) / 1.7))));
        const size_t base    = n / numRows;
        const size_t rem     = n % numRows;
        for (size_t r = 0; r < numRows; ++r)
            rowCounts.push_back(base + (r < rem ? 1 : 0));
    }

    size_t idx = 0;
    for (size_t rc : rowCounts) {
        std::vector<uintptr_t> row;
        for (size_t c = 0; c < rc && idx < n; ++c)
            row.push_back(reinterpret_cast<uintptr_t>(wins[idx++].get()));
        if (!row.empty())
            st.rows.push_back(std::move(row));
    }

    st.presetMode = false;
    syncPresetMetadataFromRows(st);
    applyWorkspaceLayout(wsId, topFocus);

    std::string desc;
    if (st.layoutIdx >= 0) {
        desc = getPresets()[st.layoutIdx].name;
    } else {
        desc = std::format("{} Apps (", n);
        for (size_t r = 0; r < st.rows.size(); ++r) {
            if (r > 0) desc += "+";
            desc += std::to_string(st.rows[r].size());
        }
        desc += ")";
    }
    postToast(std::format("Auto-Tiled {} apps → {}", n, desc));
}

void detachWindowAndReflow(uintptr_t addr) {
    if (addr == 0)
        return;
    unlockWindow(addr);
    g_minimizedOrigins.erase(addr);

    std::vector<WORKSPACEID> touched;
    for (const auto& [wsId, st] : g_wsLayouts) {
        for (uintptr_t a : collectTrackedAddrs(st)) {
            if (a == addr) {
                touched.push_back(wsId);
                break;
            }
        }
    }
    for (WORKSPACEID wsId : touched) {
        removeAndReflowWorkspace(wsId, {addr});
    }
}

// =============================================================================
// Drag Bridge Helpers
// =============================================================================

std::string getMonitorNameAt(const Vector2D& pos) {
    if (!g_pCompositor)
        return "";
    if (auto mon = g_pCompositor->getMonitorFromVector(pos))
        return mon->m_name;
    if (auto mon = g_pCompositor->getMonitorFromCursor())
        return mon->m_name;
    return "";
}

uint32_t currentMods() {
    if (!g_pInputManager)
        return 0;
    return g_pInputManager->getModsFromAllKBs();
}

PHLWINDOW getCurrentMoveWindow() {
    if (!g_pInputManager)
        return nullptr;
    if (g_pInputManager->m_dragMode != MBIND_MOVE)
        return nullptr;
    auto win = g_pInputManager->m_currentlyDraggedWindow.lock();
    if (!win || !win->m_isMapped)
        return nullptr;
    return win;
}

void emitDragPayload(const char* kind, uintptr_t addr, const Vector2D& pos, uint32_t mods) {
    const std::string mon = getMonitorNameAt(pos);
    g_drag.lastEmitPos    = pos;
    g_drag.lastMods       = mods;
    g_drag.lastMon        = mon;
    g_drag.lastEmitTime   = std::chrono::steady_clock::now();

    postSnapEvent(std::format(
        "{},{},{},{},{},{}",
        kind,
        formatAddr(addr),
        mon,
        static_cast<int>(std::lround(pos.x)),
        static_cast<int>(std::lround(pos.y)),
        mods));
}

void finishDrag(bool cancelled) {
    if (!g_drag.active) {
        g_drag.pendingAddr = 0;
        g_drag.cancelled   = false;
        return;
    }

    const uintptr_t addr = g_drag.activeAddr;
    const Vector2D  pos  = g_pInputManager ? g_pInputManager->getMouseCoordsInternal() : g_drag.lastEmitPos;
    const uint32_t  mods = currentMods();

    g_drag.active      = false;
    g_drag.pendingAddr = 0;
    g_drag.activeAddr  = 0;

    if (cancelled || g_drag.cancelled) {
        g_drag.cancelled = false;
        postSnapEvent(std::format("cancel,{}", formatAddr(addr)));
        return;
    }

    g_drag.cancelled = false;
    emitDragPayload("end", addr, pos, mods);
}

void updateDragState(bool forceEmit) {
    // If user starts manually RESIZING a locked window via mouse/border drag, unlock it immediately so we never fight them!
    if (g_pInputManager &&
        (g_pInputManager->m_dragMode == MBIND_RESIZE || g_pInputManager->m_dragMode == MBIND_RESIZE_BLOCK_RATIO ||
         g_pInputManager->m_dragMode == MBIND_RESIZE_FORCE_RATIO)) {
        if (auto rw = g_pInputManager->m_currentlyDraggedWindow.lock()) {
            unlockWindow(reinterpret_cast<uintptr_t>(rw.get()));
        }
    }

    auto win = getCurrentMoveWindow();
    if (!win) {
        if (g_drag.active) {
            finishDrag(false);
        } else {
            g_drag.pendingAddr = 0;
            g_drag.cancelled   = false;
        }
        return;
    }

    const uintptr_t addr = reinterpret_cast<uintptr_t>(win.get());
    const Vector2D  pos  = g_pInputManager->getMouseCoordsInternal();
    const uint32_t  mods = currentMods();

    if (!g_drag.active) {
        if (g_drag.pendingAddr != addr) {
            g_drag.pendingAddr = addr;
            g_drag.startPos    = pos;
            g_drag.cancelled   = false;
        }

        const double dx   = pos.x - g_drag.startPos.x;
        const double dy   = pos.y - g_drag.startPos.y;
        const double dist = std::hypot(dx, dy);

        if (dist >= 8.0) {
            g_drag.active     = true;
            g_drag.activeAddr = addr;
            g_drag.cancelled  = false;
            unlockWindow(addr);
            emitDragPayload("start", addr, pos, mods);
        }
        return;
    }

    if (g_drag.activeAddr != addr) {
        finishDrag(true);
        g_drag.pendingAddr = addr;
        g_drag.startPos    = pos;
        return;
    }

    if (g_drag.cancelled)
        return;

    const auto   now    = std::chrono::steady_clock::now();
    const auto   ms     = std::chrono::duration_cast<std::chrono::milliseconds>(now - g_drag.lastEmitTime).count();
    const double moved  = std::hypot(pos.x - g_drag.lastEmitPos.x, pos.y - g_drag.lastEmitPos.y);
    const bool   modChg = (mods != g_drag.lastMods);

    if (forceEmit || modChg || moved >= 4.0 || ms >= 20) {
        emitDragPayload("move", addr, pos, mods);
    }
}

void scheduleDeferredCheck(bool forceEmit) {
    if (!g_pEventLoopManager)
        return;
    g_pEventLoopManager->doLater([forceEmit]() { updateDragState(forceEmit); });
}

bool extractButtonEvent(const std::any& data, IPointer::SButtonEvent& out) {
    if (const auto* ev = std::any_cast<IPointer::SButtonEvent>(&data)) {
        out = *ev;
        return true;
    }
    if (const auto* map = std::any_cast<std::unordered_map<std::string, std::any>>(&data)) {
        if (auto it = map->find("event"); it != map->end()) {
            if (const auto* ev = std::any_cast<IPointer::SButtonEvent>(&it->second)) {
                out = *ev;
                return true;
            }
        }
    }
    return false;
}

bool extractAxisEvent(const std::any& data, IPointer::SAxisEvent& out) {
    if (const auto* ev = std::any_cast<IPointer::SAxisEvent>(&data)) {
        out = *ev;
        return true;
    }
    if (const auto* map = std::any_cast<std::unordered_map<std::string, std::any>>(&data)) {
        if (auto it = map->find("event"); it != map->end()) {
            if (const auto* ev = std::any_cast<IPointer::SAxisEvent>(&it->second)) {
                out = *ev;
                return true;
            }
        }
    }
    return false;
}

bool extractKeyEvent(const std::any& data, IKeyboard::SKeyEvent& out) {
    if (const auto* ev = std::any_cast<IKeyboard::SKeyEvent>(&data)) {
        out = *ev;
        return true;
    }
    if (const auto* map = std::any_cast<std::unordered_map<std::string, std::any>>(&data)) {
        if (auto it = map->find("event"); it != map->end()) {
            if (const auto* ev = std::any_cast<IKeyboard::SKeyEvent>(&it->second)) {
                out = *ev;
                return true;
            }
        }
    }
    return false;
}

std::vector<std::string> splitCsv(const std::string& arg) {
    std::vector<std::string> parts;
    std::stringstream        ss(arg);
    std::string              item;
    while (std::getline(ss, item, ',')) {
        parts.push_back(trimStr(item));
    }
    return parts;
}

// =============================================================================
// Dispatchers
// =============================================================================

SDispatchResult dispatchPlace(std::string arg) {
    // Format: "<addr|active>,<x>,<y>,<w>,<h>[,focus]"
    const auto parts = splitCsv(arg);
    if (parts.size() < 5) {
        return {.passEvent = false, .success = false, .error = "Usage: snapzone:place <addr>,<x>,<y>,<w>,<h>[,focus]"};
    }

    const uintptr_t addr = parseAddr(parts[0]);
    auto            win  = findWindowByAddr(addr);
    if (!win || !win->m_isMapped) {
        return {.passEvent = false, .success = false, .error = "Window not found"};
    }

    double x = 0, y = 0, w = 0, h = 0;
    try {
        x = std::stod(parts[1]);
        y = std::stod(parts[2]);
        w = std::stod(parts[3]);
        h = std::stod(parts[4]);
    } catch (...) {
        return {.passEvent = false, .success = false, .error = "Invalid numeric geometry"};
    }

    const bool shouldFocus = (parts.size() >= 6 && (parts[5] == "1" || parts[5] == "focus" || parts[5] == "true"));
    placeAndLock(win, {x, y, std::max(120.0, w), std::max(120.0, h)}, shouldFocus);
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchSnap(std::string arg) {
    // Format: "<addr|active>,<layoutId_or_idx>,<zoneIdx>[,announce]"
    const auto parts = splitCsv(arg);
    if (parts.size() < 3) {
        return {.passEvent = false, .success = false, .error = "Usage: snapzone:snap <addr|active>,<layoutId>,<zoneIdx>[,announce]"};
    }

    const uintptr_t addr = parseAddr(parts[0]);
    auto            win  = findWindowByAddr(addr);
    if (!win || !win->m_isMapped) {
        return {.passEvent = false, .success = false, .error = "Window not found"};
    }

    int layoutIdx = findPresetIndex(parts[1]);
    if (layoutIdx < 0) {
        try {
            layoutIdx = std::stoi(parts[1]);
        } catch (...) {
            layoutIdx = -1;
        }
    }
    int zoneIdx = 0;
    try {
        zoneIdx = std::stoi(parts[2]);
    } catch (...) {
        return {.passEvent = false, .success = false, .error = "Invalid zoneIdx"};
    }

    const bool announce = (parts.size() >= 4 && (parts[3] == "1" || parts[3] == "true"));
    snapWindowSmart(win, layoutIdx, zoneIdx, announce);
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchAutoTile(std::string arg) {
    // Format: "[forceCurrent(0|1)[,layoutId]]"
    const auto parts        = splitCsv(arg);
    bool       forcePreset  = false;
    int        forcedLayIdx = -1;

    if (!parts.empty() && (parts[0] == "1" || parts[0] == "true"))
        forcePreset = true;
    if (parts.size() >= 2) {
        forcedLayIdx = findPresetIndex(parts[1]);
        if (forcedLayIdx < 0) {
            try {
                forcedLayIdx = std::stoi(parts[1]);
            } catch (...) {
                forcedLayIdx = -1;
            }
        }
    }

    autoTileWorkspace(forcePreset, forcedLayIdx);
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchDetach(std::string arg) {
    const uintptr_t addr = parseAddr(arg.empty() ? "active" : arg);
    if (addr != 0)
        detachWindowAndReflow(addr);
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchReflow(std::string arg) {
    arg = trimStr(arg);
    if (!arg.empty()) {
        try {
            const WORKSPACEID wsId = static_cast<WORKSPACEID>(std::stoll(arg));
            if (g_wsLayouts.contains(wsId))
                applyWorkspaceLayout(wsId, 0);
            return {.passEvent = false, .success = true, .error = ""};
        } catch (...) {}
    }
    reconcileAllWorkspaces();
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchUnlock(std::string arg) {
    const uintptr_t addr = parseAddr(arg.empty() ? "active" : arg);
    unlockWindow(addr);
    return {.passEvent = false, .success = true, .error = ""};
}

SDispatchResult dispatchSync(std::string) {
    for (const auto& [wsId, _] : g_wsLayouts)
        broadcastWorkspaceState(wsId);
    return {.passEvent = false, .success = true, .error = ""};
}

} // namespace

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_handle = handle;

    const std::string HASH        = __hyprland_api_get_hash();
    const std::string CLIENT_HASH = __hyprland_api_get_client_hash();
    if (HASH != CLIENT_HASH) {
        HyprlandAPI::addNotification(
            handle,
            "[hypr-snapzones] Version mismatch with running Hyprland",
            CHyprColor{1.0f, 0.2f, 0.2f, 1.0f},
            5000);
        throw std::runtime_error("[hypr-snapzones] Version mismatch");
    }

    HyprlandAPI::addDispatcherV2(handle, "snapzone:place", dispatchPlace);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:snap", dispatchSnap);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:autotile", dispatchAutoTile);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:detach", dispatchDetach);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:reflow", dispatchReflow);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:unlock", dispatchUnlock);
    HyprlandAPI::addDispatcherV2(handle, "snapzone:sync", dispatchSync);

    g_mouseMoveCb = HyprlandAPI::registerCallbackDynamic(handle, "mouseMove", [](void*, SCallbackInfo&, std::any) {
        updateDragState(false);
    });

    g_mouseButtonCb = HyprlandAPI::registerCallbackDynamic(handle, "mouseButton", [](void*, SCallbackInfo& info, std::any data) {
        IPointer::SButtonEvent ev;
        if (extractButtonEvent(data, ev)) {
            if (g_drag.active && !g_drag.cancelled && ev.button == BTN_RIGHT && ev.state == WL_POINTER_BUTTON_STATE_PRESSED) {
                info.cancelled = true;
                postSnapEvent("cycle,1");
                return;
            }
            if (g_drag.active && ev.button == BTN_RIGHT && ev.state == WL_POINTER_BUTTON_STATE_RELEASED) {
                info.cancelled = true;
                return;
            }
        }
        scheduleDeferredCheck(true);
    });

    g_mouseAxisCb = HyprlandAPI::registerCallbackDynamic(handle, "mouseAxis", [](void*, SCallbackInfo& info, std::any data) {
        if (!g_drag.active || g_drag.cancelled)
            return;

        IPointer::SAxisEvent ev;
        if (!extractAxisEvent(data, ev))
            return;

        const auto now = std::chrono::steady_clock::now();
        const auto ms  = std::chrono::duration_cast<std::chrono::milliseconds>(now - g_drag.lastCycleTime).count();
        info.cancelled = true;
        if (ms < 140)
            return;

        const double val = (ev.deltaDiscrete != 0) ? static_cast<double>(ev.deltaDiscrete) : ev.delta;
        if (std::abs(val) < 0.01)
            return;

        g_drag.lastCycleTime = now;
        postSnapEvent(val > 0 ? "cycle,1" : "cycle,-1");
    });

    g_keyPressCb = HyprlandAPI::registerCallbackDynamic(handle, "keyPress", [](void*, SCallbackInfo& info, std::any data) {
        if (!g_drag.active && g_drag.pendingAddr == 0)
            return;

        IKeyboard::SKeyEvent ev;
        if (extractKeyEvent(data, ev)) {
            if (g_drag.active && ev.state == WL_KEYBOARD_KEY_STATE_PRESSED) {
                if (ev.keycode == KEY_ESC) {
                    g_drag.cancelled = true;
                    info.cancelled   = true;
                    postSnapEvent(std::format("cancel,{}", formatAddr(g_drag.activeAddr)));
                    return;
                }
                if (ev.keycode == KEY_TAB) {
                    info.cancelled = true;
                    postSnapEvent("cycle,1");
                    return;
                }
                if (ev.keycode == KEY_SPACE) {
                    info.cancelled = true;
                    postSnapEvent("togglegrid,1");
                    return;
                }
            }
        }

        scheduleDeferredCheck(true);
    });

    g_closeWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "closeWindow", [](void*, SCallbackInfo&, std::any data) {
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin) {
            const uintptr_t addr = reinterpret_cast<uintptr_t>(pWin->get());
            unlockWindow(addr);
            g_naturalMinW.erase(addr);
            g_minimizedOrigins.erase(addr);
            if (g_drag.active && addr == g_drag.activeAddr)
                finishDrag(true);
        }
        scheduleReconcileAll();
    });

    g_destroyWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "destroyWindow", [](void*, SCallbackInfo&, std::any data) {
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin) {
            const uintptr_t addr = reinterpret_cast<uintptr_t>(pWin->get());
            unlockWindow(addr);
            g_naturalMinW.erase(addr);
            g_minimizedOrigins.erase(addr);
            if (g_drag.active && addr == g_drag.activeAddr)
                finishDrag(true);
        }
        scheduleReconcileAll();
    });

    g_moveWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "moveWindow", [](void*, SCallbackInfo&, std::any) {
        if (!g_inInternalApply)
            scheduleReconcileAll();
    });

    g_changeFloatingCb = HyprlandAPI::registerCallbackDynamic(handle, "changeFloatingMode", [](void*, SCallbackInfo&, std::any data) {
        if (g_inInternalApply)
            return;
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin && !(*pWin)->m_isFloating) {
            const uintptr_t addr = reinterpret_cast<uintptr_t>(pWin->get());
            detachWindowAndReflow(addr);
        }
    });

    return {
        "hypr-snapzones",
        "Zero-latency native mouse-drag bridge, min-width-aware compositor placer & auto-reflow engine (2..10+ partitions)",
        "Eng: Zeyad Shehata",
        "3.0.0",
    };
}

APICALL EXPORT void PLUGIN_EXIT() {
    if (g_drag.active)
        finishDrag(true);
    g_mouseMoveCb.reset();
    g_mouseButtonCb.reset();
    g_mouseAxisCb.reset();
    g_keyPressCb.reset();
    g_closeWindowCb.reset();
    g_destroyWindowCb.reset();
    g_moveWindowCb.reset();
    g_changeFloatingCb.reset();
    g_snappedLocks.clear();
    g_wsLayouts.clear();
    g_minimizedOrigins.clear();
    g_naturalMinW.clear();
}
