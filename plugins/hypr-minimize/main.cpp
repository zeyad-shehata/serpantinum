#ifndef WLR_USE_UNSTABLE
#define WLR_USE_UNSTABLE
#endif

#include <cstdint>
#include <format>
#include <memory>
#include <string>
#include <unordered_map>

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>

namespace {

HANDLE g_handle = nullptr;

struct SWindowMinimizeHook {
    PHLWINDOWREF        window;
    CHyprSignalListener xdgStateListener;
    CHyprSignalListener xwaylandStateListener;
};

std::unordered_map<uintptr_t, SWindowMinimizeHook> g_hooks;
SP<HOOK_CALLBACK_FN>                               g_openWindowCb;
SP<HOOK_CALLBACK_FN>                               g_closeWindowCb;
SP<HOOK_CALLBACK_FN>                               g_destroyWindowCb;

void pruneExpiredHooks() {
    for (auto it = g_hooks.begin(); it != g_hooks.end();) {
        if (it->second.window.expired()) {
            it = g_hooks.erase(it);
        } else {
            ++it;
        }
    }
}

void scheduleMinimize(PHLWINDOW w) {
    if (!w || !w->m_isMapped)
        return;

    if (w->m_workspace && w->m_workspace->m_name == "special:minimized")
        return;

    PHLWINDOWREF wRef = w;
    if (!g_pEventLoopManager)
        return;

    g_pEventLoopManager->doLater([wRef]() {
        auto win = wRef.lock();
        if (!win || !win->m_isMapped)
            return;

        if (win->m_workspace && win->m_workspace->m_name == "special:minimized")
            return;

        const std::string addr = std::format("address:0x{:x}", reinterpret_cast<uintptr_t>(win.get()));
        if (win->m_pinned) {
            HyprlandAPI::invokeHyprctlCommand("dispatch", "pin " + addr);
        }
        HyprlandAPI::invokeHyprctlCommand("dispatch", "movetoworkspacesilent special:minimized," + addr);
    });
}

void attachWindow(PHLWINDOW w) {
    if (!w)
        return;

    const uintptr_t key = reinterpret_cast<uintptr_t>(w.get());
    if (g_hooks.contains(key))
        return;

    SWindowMinimizeHook hook;
    hook.window = w;

    PHLWINDOWREF wRef = w;
    bool         attached = false;

    if (auto xdg = w->m_xdgSurface.lock()) {
        if (auto toplevel = xdg->m_toplevel.lock()) {
            hook.xdgStateListener = toplevel->m_events.stateChanged.listen([wRef]() {
                auto win = wRef.lock();
                if (!win)
                    return;
                auto xdgSurf = win->m_xdgSurface.lock();
                if (!xdgSurf)
                    return;
                auto top = xdgSurf->m_toplevel.lock();
                if (!top)
                    return;
                if (top->m_state.requestsMinimize.value_or(false)) {
                    scheduleMinimize(win);
                }
            });
            attached = true;
        }
    }

    if (auto xw = w->m_xwaylandSurface.lock()) {
        hook.xwaylandStateListener = xw->m_events.stateChanged.listen([wRef]() {
            auto win = wRef.lock();
            if (!win)
                return;
            auto xsurf = win->m_xwaylandSurface.lock();
            if (!xsurf)
                return;
            if (xsurf->m_state.requestsMinimize.value_or(false)) {
                scheduleMinimize(win);
            }
        });
        attached = true;
    }

    if (attached) {
        g_hooks.emplace(key, std::move(hook));
    }
}

void detachWindow(PHLWINDOW w) {
    if (!w)
        return;
    const uintptr_t key = reinterpret_cast<uintptr_t>(w.get());
    g_hooks.erase(key);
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
        HyprlandAPI::addNotification(handle, "[hypr-minimize] Version mismatch with running Hyprland", CHyprColor{1.0f, 0.2f, 0.2f, 1.0f}, 5000);
        throw std::runtime_error("[hypr-minimize] Version mismatch");
    }

    if (g_pCompositor) {
        for (const auto& w : g_pCompositor->m_windows) {
            attachWindow(w);
        }
    }

    g_openWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "openWindow", [](void*, SCallbackInfo&, std::any data) {
        pruneExpiredHooks();
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin) {
            attachWindow(*pWin);
        }
    });

    g_closeWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "closeWindow", [](void*, SCallbackInfo&, std::any data) {
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin) {
            detachWindow(*pWin);
        }
        pruneExpiredHooks();
    });

    g_destroyWindowCb = HyprlandAPI::registerCallbackDynamic(handle, "destroyWindow", [](void*, SCallbackInfo&, std::any data) {
        if (auto* pWin = std::any_cast<PHLWINDOW>(&data); pWin && *pWin) {
            detachWindow(*pWin);
        }
        pruneExpiredHooks();
    });

    return {
        "hypr-minimize",
        "Routes native Wayland/XWayland titlebar minimize button clicks to special:minimized",
        "Eng: Zeyad Shehata",
        "1.0.0",
    };
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_openWindowCb.reset();
    g_closeWindowCb.reset();
    g_destroyWindowCb.reset();
    g_hooks.clear();
}
