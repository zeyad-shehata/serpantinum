import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    // =========================================================================
    // Built-in Snap Zone Layouts (2 up to 10 simultaneous apps!)
    // =========================================================================
    readonly property var layouts: [
        {
            id: "2",
            name: "2 Halves",
            shortName: "2",
            cols: 2,
            rows: 1,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 }
            ]
        },
        {
            id: "3",
            name: "3 Columns",
            shortName: "3",
            cols: 3,
            rows: 1,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 2, row: 0, cs: 1, rs: 1 }
            ]
        },
        {
            id: "3m",
            name: "Focus + 2",
            shortName: "3M",
            cols: 2,
            rows: 2,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 2 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 }
            ]
        },
        {
            id: "4",
            name: "4 Grid (2×2)",
            shortName: "4",
            cols: 2,
            rows: 2,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 0, row: 1, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 }
            ]
        },
        {
            id: "6",
            name: "6 Grid (3×2)",
            shortName: "6",
            cols: 3,
            rows: 2,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 2, row: 0, cs: 1, rs: 1 },
                { col: 0, row: 1, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 },
                { col: 2, row: 1, cs: 1, rs: 1 }
            ]
        },
        {
            id: "8",
            name: "8 Grid (4×2)",
            shortName: "8",
            cols: 4,
            rows: 2,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 2, row: 0, cs: 1, rs: 1 },
                { col: 3, row: 0, cs: 1, rs: 1 },
                { col: 0, row: 1, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 },
                { col: 2, row: 1, cs: 1, rs: 1 },
                { col: 3, row: 1, cs: 1, rs: 1 }
            ]
        },
        {
            id: "9",
            name: "9 Grid (3×3)",
            shortName: "9",
            cols: 3,
            rows: 3,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 2, row: 0, cs: 1, rs: 1 },
                { col: 0, row: 1, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 },
                { col: 2, row: 1, cs: 1, rs: 1 },
                { col: 0, row: 2, cs: 1, rs: 1 },
                { col: 1, row: 2, cs: 1, rs: 1 },
                { col: 2, row: 2, cs: 1, rs: 1 }
            ]
        },
        {
            id: "10",
            name: "10 Grid (5×2)",
            shortName: "10",
            cols: 5,
            rows: 2,
            zones: [
                { col: 0, row: 0, cs: 1, rs: 1 },
                { col: 1, row: 0, cs: 1, rs: 1 },
                { col: 2, row: 0, cs: 1, rs: 1 },
                { col: 3, row: 0, cs: 1, rs: 1 },
                { col: 4, row: 0, cs: 1, rs: 1 },
                { col: 0, row: 1, cs: 1, rs: 1 },
                { col: 1, row: 1, cs: 1, rs: 1 },
                { col: 2, row: 1, cs: 1, rs: 1 },
                { col: 3, row: 1, cs: 1, rs: 1 },
                { col: 4, row: 1, cs: 1, rs: 1 }
            ]
        }
    ]

    // =========================================================================
    // Persistent User Preferences (~/.config/hypr/snap-zones.json)
    // =========================================================================
    property int activeLayoutIndex: 5 // Default: "8" (8 Grid 4×2)
    property bool alwaysShowGrid: false
    property string stateFilePath: Quickshell.env("HOME") + "/.config/hypr/snap-zones.json"

    // Per-workspace snapped slot registry for Smart Zero-Overlap Auto-Refit & Swap
    // { "<wsId>": { layoutIdx: int, slots: { "<zoneIdx>": "<0xaddr>" } } }
    property var wsAssignments: ({})
    property int assignmentsRevision: 0

    // =========================================================================
    // Live Drag State (driven by libhypr-snapzones.so socket2 events)
    // =========================================================================
    property bool isDragging: false
    property string dragAddr: ""
    property int dragWsId: 1
    property string dragMonName: ""
    property real cursorGlobalX: 0
    property real cursorGlobalY: 0
    property int dragMods: 0
    property bool dragShiftHeld: (dragMods & 1) !== 0
    property bool dragGridOverride: false

    readonly property bool showFullGrid: isDragging && (alwaysShowGrid || dragShiftHeld || dragGridOverride)

    // Current monitor geometry (logical pixels)
    property real monX: 0
    property real monY: 0
    property real monW: 1920
    property real monH: 1080
    property real resL: 0
    property real resT: 44
    property real resR: 0
    property real resB: 0

    // Crisp, uniform frame spacing: 2px Hyprland border + 8px clear gap on every side
    readonly property int borderSize: 2
    readonly property int gapOut: 8
    readonly property int gapIn: 8
    readonly property int outerInset: gapOut + borderSize           // 10px from edge to window content
    readonly property int innerStep: gapIn + (2 * borderSize)       // 12px between contents (= 8px visible gap between 2px borders)

    readonly property real usableLocalX: resL + outerInset
    readonly property real usableLocalY: resT + outerInset
    readonly property real usableW: Math.max(240, monW - resL - resR - (2 * outerInset))
    readonly property real usableH: Math.max(240, monH - resT - resB - (2 * outerInset))

    // Currently highlighted target during drag:
    // { source: "dock"|"grid"|"edge", layoutIdx, zoneIdx, label, x, y, w, h }
    property var activeTarget: null

    // Which layout's full wireframe should be shown across the screen right now?
    // When hovering a layout in the Top Dock, preview THAT ENTIRE layout cleanly on desktop!
    readonly property int previewLayoutIndex: {
        if (activeTarget && activeTarget.source === "dock") return activeTarget.layoutIdx;
        if (showFullGrid) return activeLayoutIndex;
        return -1;
    }

    // Interactive Control Hub (Super + Z)
    property bool hubOpen: false
    property string hubTargetAddr: ""

    // Subtle toast pill
    property string toastText: ""
    property bool toastVisible: false

    // Top Dock layout constants (exact pixel math for zero-drift hit testing)
    readonly property int dockCardW: 80
    readonly property int dockCardH: 48
    readonly property int dockCardGap: 8
    readonly property int dockPadX: 14
    readonly property int dockPadTop: 12
    readonly property int dockPadBottom: 32
    readonly property int dockW: (layouts.length * dockCardW) + ((layouts.length - 1) * dockCardGap) + (2 * dockPadX)
    readonly property int dockH: dockPadTop + dockCardH + dockPadBottom
    readonly property real dockLocalX: Math.round((monW - dockW) / 2)
    readonly property real dockLocalY: resT + 10

    // =========================================================================
    // Dynamic Theme Palette synced with Serpantinum (Obsidian + Matugen safe!)
    // =========================================================================
    property color colBase: "#0d1117"
    property color colSurface0: "#1b2023"
    property color colSurface1: "#262b2e"
    property color colSurface2: "#303538"
    property color colText: "#dfe3e7"
    property color colSubtext: "#9aa5ae"
    property color colAccent: "#8ccff0"
    property color colDanger: "#ffb4ab"

    readonly property color colOnAccent: {
        let lum = (0.299 * colAccent.r) + (0.587 * colAccent.g) + (0.114 * colAccent.b);
        return lum > 0.55 ? "#0a0c10" : "#ffffff";
    }

    // =========================================================================
    // Startup & File Watchers
    // =========================================================================
    Component.onCompleted: {
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        applyColors();
        loadPrefs();
        syncMonitorGeometry("");
        initSyncTimer.restart();
    }

    Timer {
        id: initSyncTimer
        interval: 220
        repeat: false
        onTriggered: {
            Hyprland.refreshMonitors();
            Hyprland.refreshToplevels();
            root.syncMonitorGeometry("");
            Hyprland.dispatch("snapzone:sync");
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.local/state/serpantinum/qs_colors.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.applyColors()
    }

    FileView {
        id: prefsFile
        path: root.stateFilePath
        watchChanges: false
        blockLoading: true
        printErrors: false
        onLoaded: root.loadPrefs()
    }

    function applyColors() {
        try {
            let txt = colorsFile.text();
            if (!txt || txt.trim() === "") return;
            let c = JSON.parse(txt);
            if (c.base) colBase = c.base;
            if (c.surface0) colSurface0 = c.surface0;
            if (c.surface1) colSurface1 = c.surface1;
            if (c.surface2) colSurface2 = c.surface2;
            if (c.text) colText = c.text;
            if (c.subtext1) colSubtext = c.subtext1;
            else if (c.subtext0) colSubtext = c.subtext0;
            if (c.blue) colAccent = c.blue;
            else if (c.mauve) colAccent = c.mauve;
            if (c.red) colDanger = c.red;
        } catch (e) {}
    }

    function loadPrefs() {
        try {
            let txt = prefsFile.text();
            if (!txt || txt.trim() === "") return;
            let p = JSON.parse(txt);
            if (p.layoutId) {
                let idx = findLayoutIndex(String(p.layoutId));
                if (idx >= 0) root.activeLayoutIndex = idx;
            }
            if (typeof p.alwaysShowGrid === "boolean") {
                root.alwaysShowGrid = p.alwaysShowGrid;
            }
        } catch (e) {}
    }

    Process {
        id: savePrefsProc
        running: false
    }

    function savePrefs() {
        let lay = layouts[activeLayoutIndex];
        let json = JSON.stringify({
            layoutId: lay ? lay.id : "8",
            alwaysShowGrid: root.alwaysShowGrid
        }, null, 2);
        savePrefsProc.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s\\n' \"$2\" > \"$1\"",
            "_", root.stateFilePath, json
        ];
        savePrefsProc.running = false;
        savePrefsProc.running = true;
    }

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
        function onReloadFailed(err) { Quickshell.inhibitReloadPopup(); }
    }

    // =========================================================================
    // Toast Helper
    // =========================================================================
    Timer {
        id: toastTimer
        interval: 1700
        repeat: false
        onTriggered: root.toastVisible = false
    }

    function showToast(msg) {
        root.toastText = msg;
        root.toastVisible = true;
        toastTimer.restart();
    }

    // =========================================================================
    // IPC Interface: quickshell ipc -c snap-zones call zones <cmd>
    // =========================================================================
    IpcHandler {
        target: "zones"

        function toggleHub() {
            if (root.hubOpen) root.closeHub();
            else root.openHub();
        }

        function openHub() { root.openHub(); }
        function closeHub() { root.closeHub(); }

        function toggleGridMode() {
            root.alwaysShowGrid = !root.alwaysShowGrid;
            root.savePrefs();
            let lay = root.layouts[root.activeLayoutIndex];
            root.showToast("Drag Grid Mode: " + (root.alwaysShowGrid ? ("ON (" + lay.name + ")") : "OFF (Top Dock + Shift)"));
        }

        function cycleLayout(dir: int) {
            root.stepLayout(dir >= 0 ? 1 : -1, true);
        }

        function setLayout(layoutId: string) {
            let idx = root.findLayoutIndex(layoutId);
            if (idx >= 0) {
                root.activeLayoutIndex = idx;
                root.savePrefs();
                root.showToast("Snap Layout: " + root.layouts[idx].name);
            }
        }

        function snapActive(zoneNum: int) {
            root.snapActiveWindowToZone(zoneNum);
        }

        function autoTile() {
            root.autoTileWorkspace(false);
        }

        function tileCurrent() {
            root.autoTileWorkspace(true);
        }

        function status(): string {
            let lay = root.layouts[root.activeLayoutIndex];
            return JSON.stringify({
                activeLayout: lay ? lay.id : "8",
                layoutName: lay ? lay.name : "8 Grid (4×2)",
                alwaysShowGrid: root.alwaysShowGrid,
                isDragging: root.isDragging,
                hubOpen: root.hubOpen,
                monitor: { name: root.dragMonName, w: root.monW, h: root.monH, resT: root.resT }
            });
        }
    }

    // =========================================================================
    // Geometry & Layout Helpers
    // =========================================================================
    function findLayoutIndex(layoutId) {
        let low = String(layoutId || "").toLowerCase();
        for (let i = 0; i < layouts.length; i++) {
            if (layouts[i].id === low) return i;
        }
        return -1;
    }

    function stepLayout(delta, announce) {
        let n = layouts.length;
        root.activeLayoutIndex = ((root.activeLayoutIndex + delta) % n + n) % n;
        savePrefs();
        if (announce) {
            showToast("Snap Layout: " + layouts[root.activeLayoutIndex].name);
        }
        if (root.isDragging) {
            updateHoverTarget();
        }
    }

    function syncMonitorGeometry(monName) {
        let list = (Hyprland.monitors && Hyprland.monitors.values) ? Hyprland.monitors.values : [];
        let chosen = null;

        if (monName && monName !== "") {
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].name === monName) {
                    chosen = list[i];
                    break;
                }
            }
        }
        if (!chosen && Hyprland.focusedMonitor) chosen = Hyprland.focusedMonitor;
        if (!chosen && list.length > 0) chosen = list[0];
        if (!chosen) return;

        let ipc = chosen.lastIpcObject || {};
        let scale = Number(ipc.scale || chosen.scale || 1.0);
        if (scale <= 0) scale = 1.0;
        let transform = Number(ipc.transform || 0);
        let rawW = Number(ipc.width || chosen.width || 1920);
        let rawH = Number(ipc.height || chosen.height || 1080);
        let logW = Math.floor(((transform % 2) === 1 ? rawH : rawW) / scale);
        let logH = Math.floor(((transform % 2) === 1 ? rawW : rawH) / scale);

        let res = ipc.reserved || [0, 44, 0, 0];
        root.dragMonName = String(chosen.name || ipc.name || "");
        root.monX = Number(ipc.x !== undefined ? ipc.x : (chosen.x || 0));
        root.monY = Number(ipc.y !== undefined ? ipc.y : (chosen.y || 0));
        root.monW = logW > 0 ? logW : 1920;
        root.monH = logH > 0 ? logH : 1080;
        root.resL = Number(res[0] || 0);
        root.resT = Number(res[1] || 0);
        root.resR = Number(res[2] || 0);
        root.resB = Number(res[3] || 0);
    }

    // Exact pixel-perfect zone geometry (zero rounding drift, exact 8px visible gap between borders)
    function computeZoneRect(layout, zoneIdx) {
        if (!layout || zoneIdx < 0 || zoneIdx >= layout.zones.length) {
            return { x: usableLocalX, y: usableLocalY, w: usableW, h: usableH };
        }
        let z = layout.zones[zoneIdx];
        let cols = layout.cols;
        let rows = layout.rows;
        let step = innerStep;

        let cellW = (usableW - ((cols - 1) * step)) / cols;
        let cellH = (usableH - ((rows - 1) * step)) / rows;

        let x1 = usableLocalX + Math.round(z.col * (cellW + step));
        let y1 = usableLocalY + Math.round(z.row * (cellH + step));
        let x2 = (z.col + z.cs >= cols)
            ? (usableLocalX + usableW)
            : (usableLocalX + Math.round(((z.col + z.cs) * (cellW + step)) - step));
        let y2 = (z.row + z.rs >= rows)
            ? (usableLocalY + usableH)
            : (usableLocalY + Math.round(((z.row + z.rs) * (cellH + step)) - step));

        return {
            x: x1,
            y: y1,
            w: Math.max(120, x2 - x1),
            h: Math.max(120, y2 - y1)
        };
    }

    // =========================================================================
    // Window / Workspace Helpers & Smart Zero-Overlap Slot Manager
    // =========================================================================
    function normalizeAddr(raw) {
        if (!raw) return "";
        let s = String(raw).trim().toLowerCase();
        if (s === "" || s === "0x0" || s === "0") return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    function getWorkspaceWindows(wsId) {
        let list = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        let out = [];
        for (let i = 0; i < list.length; i++) {
            let t = list[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false || ipc.hidden === true) continue;
            if (ipc.pinned === true) continue;
            let wsObj = t.workspace || ipc.workspace || null;
            let id = (wsObj && wsObj.id !== undefined) ? Number(wsObj.id) : -999;
            let name = (wsObj && wsObj.name) ? String(wsObj.name) : "";
            if (id !== wsId || name.indexOf("special:") === 0) continue;
            let addr = normalizeAddr(t.address || ipc.address || "");
            if (addr === "") continue;
            let at = ipc.at || [0, 0];
            let sz = ipc.size || [400, 400];
            let appClass = String(ipc["class"] || ipc.initialClass || "App");
            let fOrder = (ipc.focusHistoryID !== undefined) ? Number(ipc.focusHistoryID) : (1000 + i);
            out.push({
                addr: addr,
                appClass: appClass,
                x: Number(at[0] || 0),
                y: Number(at[1] || 0),
                w: Number(sz[0] || 400),
                h: Number(sz[1] || 400),
                cx: Number(at[0] || 0) + (Number(sz[0] || 400) / 2),
                cy: Number(at[1] || 0) + (Number(sz[1] || 400) / 2),
                fOrder: fOrder
            });
        }
        return out;
    }

    function findWindowWorkspaceId(rawAddr) {
        let addr = normalizeAddr(rawAddr);
        let list = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        for (let i = 0; i < list.length; i++) {
            let t = list[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            let a = normalizeAddr(t.address || ipc.address || "");
            if (a === addr) {
                let wsObj = t.workspace || ipc.workspace || null;
                if (wsObj && wsObj.id > 0) return Number(wsObj.id);
            }
        }
        return (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
            ? Number(Hyprland.focusedWorkspace.id)
            : 1;
    }

    function getActiveWindowAddress() {
        let list = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        let bestAddr = "";
        let bestOrder = 999999;
        for (let i = 0; i < list.length; i++) {
            let t = list[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false || ipc.hidden === true) continue;
            let wsName = (ipc.workspace && ipc.workspace.name) ? String(ipc.workspace.name) : "";
            if (wsName.indexOf("special:") === 0) continue;
            let a = normalizeAddr(t.address || ipc.address || "");
            if (a === "") continue;
            let fOrder = (ipc.focusHistoryID !== undefined) ? Number(ipc.focusHistoryID) : 99999;
            if (Boolean(t.activated) || fOrder < bestOrder) {
                bestOrder = Boolean(t.activated) ? -1 : fOrder;
                bestAddr = a;
            }
        }
        return bestAddr;
    }

    function friendlyAppName(appClass) {
        let c = String(appClass || "App");
        if (c === "code_code" || c === "Code" || c === "code") return "VS Code";
        if (c === "org.gnome.Nautilus") return "Files";
        if (c.indexOf("telegram") >= 0) return "Telegram";
        if (c.indexOf("brave") >= 0) return "Brave";
        if (c === "antigravity") return "Antigravity";
        if (c === "liner") return "Liner";
        if (c === "kitty") return "Terminal";
        if (c.length > 14) return c.substring(0, 13) + "…";
        return c;
    }

    // Native compositor placement (strips XDG/XWayland min_size & enforces exact frame!)
    function placeWindowExact(rawAddr, localRect, shouldFocus) {
        let addr = normalizeAddr(rawAddr);
        if (addr === "" || !localRect) return;
        let gx = Math.round(root.monX + localRect.x);
        let gy = Math.round(root.monY + localRect.y);
        let gw = Math.max(120, Math.round(localRect.w));
        let gh = Math.max(120, Math.round(localRect.h));
        Hyprland.dispatch(
            "snapzone:place " + addr + "," + gx + "," + gy + "," + gw + "," + gh + "," + (shouldFocus ? "1" : "0")
        );
    }

    function pruneWorkspaceState(wsId) {
        let key = String(wsId);
        let st = root.wsAssignments[key];
        if (!st) return null;
        let liveWins = getWorkspaceWindows(wsId);
        let liveSet = {};
        for (let i = 0; i < liveWins.length; i++) liveSet[liveWins[i].addr] = true;

        let cleanSlots = {};
        let keys = Object.keys(st.slots || {});
        for (let i = 0; i < keys.length; i++) {
            let k = keys[i];
            let a = st.slots[k];
            if (liveSet[a]) cleanSlots[k] = a;
        }
        st.slots = cleanSlots;
        return st;
    }

    function removeWindowFromAllAssignments(rawAddr) {
        let addr = normalizeAddr(rawAddr);
        if (addr === "") return;
        let all = Object.assign({}, root.wsAssignments);
        let changed = false;
        let wsKeys = Object.keys(all);
        for (let i = 0; i < wsKeys.length; i++) {
            let st = all[wsKeys[i]];
            if (!st || !st.slots) continue;
            let sKeys = Object.keys(st.slots);
            for (let j = 0; j < sKeys.length; j++) {
                if (st.slots[sKeys[j]] === addr) {
                    delete st.slots[sKeys[j]];
                    changed = true;
                }
            }
        }
        if (changed) {
            root.wsAssignments = all;
            root.assignmentsRevision++;
        }
    }

    // Lookup what app currently occupies (layoutIdx, zoneIdx) on the active workspace (for live badges!)
    function occupantLabelForZone(layoutIdx, zoneIdx) {
        let _rev = root.assignmentsRevision;
        let key = String(root.dragWsId);
        let st = root.wsAssignments[key];
        if (!st || st.layoutIdx !== layoutIdx || !st.slots) return "";
        let occAddr = st.slots[String(zoneIdx)];
        if (!occAddr || occAddr === root.dragAddr) return "";
        let wins = getWorkspaceWindows(root.dragWsId);
        for (let i = 0; i < wins.length; i++) {
            if (wins[i].addr === occAddr) return friendlyAppName(wins[i].appClass);
        }
        return "";
    }

    function rectsOverlap(a, b) {
        return !(a.x + a.w <= b.x + 4 || b.x + b.w <= a.x + 4 || a.y + a.h <= b.y + 4 || b.y + b.h <= a.y + 4);
    }

    // =========================================================================
    // SMART ZERO-OVERLAP SNAP + AUTO-REFIT + AUTO-REFLOW (Native C++ Engine)
    // =========================================================================
    function applySnapStateEvent(raw) {
        let parts = String(raw || "").split("|");
        if (parts.length < 2) return;
        let wsKey = String(parts[0]).trim();
        let layIdx = Number(parts[1]);
        let slotStr = parts.length >= 3 ? String(parts[2]).trim() : "";

        let nextAll = Object.assign({}, root.wsAssignments);
        if (layIdx < 0 || slotStr === "") {
            delete nextAll[wsKey];
        } else {
            let slots = {};
            let pairs = slotStr.split(",");
            for (let i = 0; i < pairs.length; i++) {
                let kv = pairs[i].split(":");
                if (kv.length === 2) {
                    let zi = String(kv[0]).trim();
                    let a = normalizeAddr(kv[1]);
                    if (zi !== "" && a !== "") slots[zi] = a;
                }
            }
            nextAll[wsKey] = { layoutIdx: layIdx, slots: slots };
        }
        root.wsAssignments = nextAll;
        root.assignmentsRevision++;
    }

    function snapWindowSmart(rawAddr, layoutIdx, zoneIdx, announce) {
        let addr = (rawAddr === "active") ? "active" : normalizeAddr(rawAddr);
        if (addr === "") return;
        let lay = layouts[layoutIdx];
        if (!lay || zoneIdx < 0 || zoneIdx >= lay.zones.length) return;
        Hyprland.dispatch(
            "snapzone:snap " + addr + "," + lay.id + "," + zoneIdx + "," + (announce ? "1" : "0")
        );
    }

    function snapActiveWindowToZone(zoneNum) {
        let lay = layouts[root.activeLayoutIndex];
        if (!lay) return;

        let idx = zoneNum - 1;
        if (idx < 0 || idx >= lay.zones.length) {
            showToast(lay.name + " has " + lay.zones.length + " zones (1–" + lay.zones.length + ")");
            return;
        }

        let addr = root.hubTargetAddr !== "" ? root.hubTargetAddr : "active";
        snapWindowSmart(addr, root.activeLayoutIndex, idx, true);
    }

    function autoTileWorkspace(forceCurrentLayout) {
        if (forceCurrentLayout) {
            let lay = layouts[root.activeLayoutIndex];
            if (!lay) return;
            Hyprland.dispatch("snapzone:autotile 1," + lay.id);
        } else {
            Hyprland.dispatch("snapzone:autotile 0");
        }
    }

    // =========================================================================
    // Hit Testing (Top Dock -> Full Grid -> Screen Edges)
    // =========================================================================
    function updateHoverTarget() {
        if (!root.isDragging) {
            root.activeTarget = null;
            return;
        }

        let lx = root.cursorGlobalX - root.monX;
        let ly = root.cursorGlobalY - root.monY;

        // 1. Top Floating Snap Layouts Dock (works in BOTH Normal & Grid mode!)
        let dockHitPad = 12;
        if (lx >= dockLocalX - dockHitPad && lx <= dockLocalX + dockW + dockHitPad &&
            ly >= dockLocalY - dockHitPad && ly <= dockLocalY + dockH + dockHitPad) {

            for (let i = 0; i < layouts.length; i++) {
                let cx = dockLocalX + dockPadX + (i * (dockCardW + dockCardGap));
                let cy = dockLocalY + dockPadTop;
                if (lx >= cx - 3 && lx <= cx + dockCardW + 3 &&
                    ly >= cy - 4 && ly <= cy + dockCardH + 16) {

                    let lay = layouts[i];
                    let pad = 4;
                    let innerX = cx + pad;
                    let innerY = cy + pad;
                    let innerW = dockCardW - (2 * pad);
                    let innerH = dockCardH - (2 * pad);

                    let rx = Math.max(0.001, Math.min(0.999, (lx - innerX) / innerW));
                    let ry = Math.max(0.001, Math.min(0.999, (ly - innerY) / innerH));

                    let hitZone = 0;
                    for (let zi = 0; zi < lay.zones.length; zi++) {
                        let z = lay.zones[zi];
                        let zx1 = z.col / lay.cols;
                        let zy1 = z.row / lay.rows;
                        let zx2 = (z.col + z.cs) / lay.cols;
                        let zy2 = (z.row + z.rs) / lay.rows;
                        if (rx >= zx1 && rx <= zx2 && ry >= zy1 && ry <= zy2) {
                            hitZone = zi;
                            break;
                        }
                    }

                    let r = computeZoneRect(lay, hitZone);
                    root.activeTarget = {
                        source: "dock",
                        layoutIdx: i,
                        zoneIdx: hitZone,
                        label: lay.name + "  •  Zone " + (hitZone + 1) + "/" + lay.zones.length,
                        x: r.x, y: r.y, w: r.w, h: r.h
                    };
                    return;
                }
            }

            root.activeTarget = null;
            return;
        }

        // 2. Full-Screen Partition Grid (Grid Mode ON, Shift held, or Scroll/R-Click)
        if (root.showFullGrid) {
            let lay = layouts[root.activeLayoutIndex];
            if (lay) {
                let rx = Math.max(0.001, Math.min(0.999, (lx - usableLocalX) / usableW));
                let ry = Math.max(0.001, Math.min(0.999, (ly - usableLocalY) / usableH));
                let hitZone = 0;
                for (let zi = 0; zi < lay.zones.length; zi++) {
                    let z = lay.zones[zi];
                    let zx1 = z.col / lay.cols;
                    let zy1 = z.row / lay.rows;
                    let zx2 = (z.col + z.cs) / lay.cols;
                    let zy2 = (z.row + z.rs) / lay.rows;
                    if (rx >= zx1 && rx <= zx2 && ry >= zy1 && ry <= zy2) {
                        hitZone = zi;
                        break;
                    }
                }
                let r = computeZoneRect(lay, hitZone);
                root.activeTarget = {
                    source: "grid",
                    layoutIdx: root.activeLayoutIndex,
                    zoneIdx: hitZone,
                    label: lay.name + "  •  Zone " + (hitZone + 1) + "/" + lay.zones.length,
                    x: r.x, y: r.y, w: r.w, h: r.h
                };
                return;
            }
        }

        // 3. Classic Screen Edge & Corner Snapping
        let edgeMargin = 22;
        let cornerSpan = 130;
        let nearLeft = lx <= (resL + edgeMargin);
        let nearRight = lx >= (monW - resR - edgeMargin);
        let nearTopBand = ly <= (resT + cornerSpan);
        let nearBotBand = ly >= (monH - resB - cornerSpan);

        if (nearLeft || nearRight) {
            let quadLayout = layouts[3]; // "4" (2×2)
            let halfLayout = layouts[0]; // "2" (1×2)
            if (nearLeft && nearTopBand) {
                let r = computeZoneRect(quadLayout, 0);
                root.activeTarget = { source: "edge", layoutIdx: 3, zoneIdx: 0, label: "Top-Left Quarter", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
            if (nearLeft && nearBotBand) {
                let r = computeZoneRect(quadLayout, 2);
                root.activeTarget = { source: "edge", layoutIdx: 3, zoneIdx: 2, label: "Bottom-Left Quarter", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
            if (nearRight && nearTopBand) {
                let r = computeZoneRect(quadLayout, 1);
                root.activeTarget = { source: "edge", layoutIdx: 3, zoneIdx: 1, label: "Top-Right Quarter", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
            if (nearRight && nearBotBand) {
                let r = computeZoneRect(quadLayout, 3);
                root.activeTarget = { source: "edge", layoutIdx: 3, zoneIdx: 3, label: "Bottom-Right Quarter", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
            if (nearLeft) {
                let r = computeZoneRect(halfLayout, 0);
                root.activeTarget = { source: "edge", layoutIdx: 0, zoneIdx: 0, label: "Left Half", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
            if (nearRight) {
                let r = computeZoneRect(halfLayout, 1);
                root.activeTarget = { source: "edge", layoutIdx: 0, zoneIdx: 1, label: "Right Half", x: r.x, y: r.y, w: r.w, h: r.h };
                return;
            }
        }

        root.activeTarget = null;
    }

    // =========================================================================
    // Control Hub Open/Close
    // =========================================================================
    function openHub() {
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        syncMonitorGeometry("");
        root.hubTargetAddr = getActiveWindowAddress();
        root.dragWsId = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
            ? Number(Hyprland.focusedWorkspace.id)
            : 1;
        root.hubOpen = true;
    }

    function closeHub() {
        root.hubOpen = false;
        root.hubTargetAddr = "";
    }

    // =========================================================================
    // Deferred Drop Execution (ensures Hyprland drag state is 100% finished)
    // =========================================================================
    property var pendingDropAction: null

    Timer {
        id: dropSnapTimer
        interval: 15
        repeat: false
        onTriggered: {
            let act = root.pendingDropAction;
            root.pendingDropAction = null;
            if (!act) return;
            if (act.detachOnly) {
                Hyprland.dispatch("snapzone:detach " + act.addr);
                return;
            }
            if (act.source === "dock" && act.layoutIdx >= 0 && act.layoutIdx < root.layouts.length) {
                root.activeLayoutIndex = act.layoutIdx;
                root.savePrefs();
            }
            root.snapWindowSmart(act.addr, act.layoutIdx, act.zoneIdx, false);
        }
    }

    // =========================================================================
    // Native Hyprland socket2 Event Bridge (from libhypr-snapzones.so)
    // =========================================================================
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "snapstate") {
                root.applySnapStateEvent(String(event.data || ""));
                return;
            }
            if (event.name === "snaptoast") {
                let msg = String(event.data || "").trim();
                if (msg !== "") root.showToast(msg);
                return;
            }
            if (event.name === "closewindow") {
                let closedAddr = root.normalizeAddr(String(event.data || ""));
                if (closedAddr !== "") root.removeWindowFromAllAssignments(closedAddr);
                return;
            }

            if (event.name !== "snapdrag") return;
            let raw = String(event.data || "").trim();
            if (raw === "") return;

            let parts = raw.split(",");
            let kind = parts[0];

            if (kind === "start") {
                if (root.hubOpen) root.closeHub();
                Hyprland.refreshMonitors();
                Hyprland.refreshToplevels();

                let addr = root.normalizeAddr(parts[1] || "");
                let mon = parts[2] || "";
                let gx = Number(parts[3] || 0);
                let gy = Number(parts[4] || 0);
                let mods = Number(parts[5] || 0);

                root.syncMonitorGeometry(mon);
                root.dragAddr = addr;
                root.dragWsId = root.findWindowWorkspaceId(addr);
                root.cursorGlobalX = gx;
                root.cursorGlobalY = gy;
                root.dragMods = mods;
                root.dragGridOverride = false;
                root.isDragging = true;
                root.updateHoverTarget();
                return;
            }

            if (kind === "move") {
                if (!root.isDragging) return;
                let mon = parts[2] || "";
                if (mon !== "" && mon !== root.dragMonName) {
                    root.syncMonitorGeometry(mon);
                }
                root.cursorGlobalX = Number(parts[3] || root.cursorGlobalX);
                root.cursorGlobalY = Number(parts[4] || root.cursorGlobalY);
                root.dragMods = Number(parts[5] || 0);
                root.updateHoverTarget();
                return;
            }

            if (kind === "cycle") {
                if (!root.isDragging) return;
                let dir = Number(parts[1] || 1);
                root.dragGridOverride = true;
                root.stepLayout(dir >= 0 ? 1 : -1, false);
                return;
            }

            if (kind === "togglegrid") {
                if (!root.isDragging) return;
                if (root.showFullGrid) {
                    root.dragGridOverride = false;
                    root.alwaysShowGrid = false;
                } else {
                    root.dragGridOverride = true;
                    root.alwaysShowGrid = true;
                }
                root.savePrefs();
                root.updateHoverTarget();
                return;
            }

            if (kind === "cancel") {
                root.isDragging = false;
                root.dragGridOverride = false;
                root.activeTarget = null;
                root.dragAddr = "";
                return;
            }

            if (kind === "end") {
                let addr = root.normalizeAddr(parts[1] || root.dragAddr);
                let mon = parts[2] || root.dragMonName;
                if (mon !== "" && mon !== root.dragMonName) {
                    root.syncMonitorGeometry(mon);
                }
                root.cursorGlobalX = Number(parts[3] || root.cursorGlobalX);
                root.cursorGlobalY = Number(parts[4] || root.cursorGlobalY);
                root.dragMods = Number(parts[5] || 0);
                root.updateHoverTarget();

                let target = root.activeTarget;
                root.isDragging = false;
                root.dragGridOverride = false;
                root.activeTarget = null;
                root.dragAddr = "";

                if (target && addr !== "") {
                    root.pendingDropAction = {
                        addr: addr,
                        source: target.source,
                        layoutIdx: target.layoutIdx,
                        zoneIdx: target.zoneIdx
                    };
                    dropSnapTimer.restart();
                } else if (addr !== "") {
                    // User dropped window freely (not in a zone) -> detach & auto-reflow remaining windows!
                    root.removeWindowFromAllAssignments(addr);
                    root.pendingDropAction = {
                        addr: addr,
                        detachOnly: true
                    };
                    dropSnapTimer.restart();
                }
            }
        }
    }

    // =========================================================================
    // Screen Resolver
    // =========================================================================
    function resolveActiveScreen() {
        let targetName = root.dragMonName;
        if ((!targetName || targetName === "") && Hyprland.focusedMonitor) {
            targetName = Hyprland.focusedMonitor.name;
        }
        if (targetName && Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === targetName) return Quickshell.screens[i];
            }
        }
        return (Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null;
    }

    // =========================================================================
    // 1. CLICK-THROUGH DRAG OVERLAY (100% Input-Transparent via Region {})
    // =========================================================================
    Region { id: emptyMask }

    PanelWindow {
        id: dragOverlay

        screen: root.resolveActiveScreen()
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypr-snap-zones"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: emptyMask
        color: "transparent"
        visible: root.isDragging || dragRoot.opacity > 0.01

        Item {
            id: dragRoot
            anchors.fill: parent
            opacity: root.isDragging ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
            }

            // -----------------------------------------------------------------
            // A. Full-Screen Partition Grid (shows BOTH on Full-Grid mode AND
            //    whenever hovering any layout card in the Top Dock!)
            // -----------------------------------------------------------------
            Item {
                id: fullGridLayer
                anchors.fill: parent
                readonly property bool gridActive: root.previewLayoutIndex >= 0
                readonly property int shownLayoutIdx: gridActive ? root.previewLayoutIndex : root.activeLayoutIndex
                opacity: gridActive ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.28)
                }

                Repeater {
                    model: root.layouts[fullGridLayer.shownLayoutIdx]
                        ? root.layouts[fullGridLayer.shownLayoutIdx].zones.length
                        : 0

                    delegate: Rectangle {
                        required property int index
                        readonly property var lay: root.layouts[fullGridLayer.shownLayoutIdx]
                        readonly property var zr: root.computeZoneRect(lay, index)
                        readonly property bool isHit: root.activeTarget !== null
                            && root.activeTarget.layoutIdx === fullGridLayer.shownLayoutIdx
                            && root.activeTarget.zoneIdx === index
                        readonly property string occName: root.occupantLabelForZone(fullGridLayer.shownLayoutIdx, index)

                        x: zr.x
                        y: zr.y
                        width: zr.w
                        height: zr.h
                        radius: 13
                        color: isHit
                            ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.24)
                            : Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.46)
                        border.width: isHit ? 3 : 1.5
                        border.color: isHit
                            ? root.colAccent
                            : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.22)

                        Behavior on color { ColorAnimation { duration: 85 } }
                        Behavior on border.color { ColorAnimation { duration: 85 } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: isHit ? 48 : 42
                                height: isHit ? 48 : 42
                                radius: 24
                                color: isHit
                                    ? root.colAccent
                                    : Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.86)
                                border.width: 1.5
                                border.color: isHit
                                    ? root.colAccent
                                    : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.24)

                                Behavior on width { NumberAnimation { duration: 90 } }
                                Behavior on height { NumberAnimation { duration: 90 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: String(index + 1)
                                    color: isHit ? root.colOnAccent : root.colText
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: isHit ? 19 : 16
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                radius: 7
                                color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.78)
                                width: dimTxt.implicitWidth + 14
                                height: 20

                                Text {
                                    id: dimTxt
                                    anchors.centerIn: parent
                                    text: Math.round(zr.w) + " × " + Math.round(zr.h)
                                    color: isHit ? root.colAccent : root.colSubtext
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }

                            // Occupied indicator (shows which app is currently in this partition)
                            Rectangle {
                                visible: occName !== ""
                                anchors.horizontalCenter: parent.horizontalCenter
                                radius: 7
                                color: isHit
                                    ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.90)
                                    : Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 0.92)
                                width: occTxt.implicitWidth + 14
                                height: 20

                                Text {
                                    id: occTxt
                                    anchors.centerIn: parent
                                    text: isHit ? ("⇄ " + occName) : occName
                                    color: isHit ? root.colOnAccent : root.colText
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // B. Edge/Corner Destination Preview Box (Left/Right/Quarters)
            // -----------------------------------------------------------------
            Rectangle {
                id: previewZoneRect
                readonly property bool activePreview: root.activeTarget !== null && root.activeTarget.source === "edge"
                visible: opacity > 0.01
                opacity: activePreview ? 1.0 : 0.0
                x: activePreview ? root.activeTarget.x : root.usableLocalX
                y: activePreview ? root.activeTarget.y : root.usableLocalY
                width: activePreview ? root.activeTarget.w : 200
                height: activePreview ? root.activeTarget.h : 200
                radius: 13
                color: Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.24)
                border.width: 3
                border.color: root.colAccent

                Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                Behavior on x { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.centerIn: parent
                    radius: 12
                    color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.90)
                    border.width: 1
                    border.color: Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.75)
                    width: previewLabelCol.implicitWidth + 28
                    height: previewLabelCol.implicitHeight + 16

                    Column {
                        id: previewLabelCol
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: previewZoneRect.activePreview ? root.activeTarget.label : ""
                            color: root.colText
                            font.family: "JetBrains Mono"
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: previewZoneRect.activePreview
                                ? (Math.round(root.activeTarget.w) + " × " + Math.round(root.activeTarget.h) + " px")
                                : ""
                            color: root.colSubtext
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // C. Top Floating Snap Layouts Dock (2, 3, 3M, 4, 6, 8, 9, 10)
            // -----------------------------------------------------------------
            Rectangle {
                id: topDock
                x: root.dockLocalX
                y: root.isDragging ? root.dockLocalY : (root.dockLocalY - 22)
                width: root.dockW
                height: root.dockH
                radius: 16
                color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.94)
                border.width: 1.5
                border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)

                Behavior on y {
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }

                // 8 Visual Mini-Layout Cards
                Row {
                    x: root.dockPadX
                    y: root.dockPadTop
                    spacing: root.dockCardGap

                    Repeater {
                        model: root.layouts.length

                        delegate: Rectangle {
                            required property int index
                            readonly property var lay: root.layouts[index]
                            readonly property bool isCurrentLayout: index === root.activeLayoutIndex
                            readonly property bool isDockHovered: root.activeTarget !== null
                                && root.activeTarget.source === "dock"
                                && root.activeTarget.layoutIdx === index

                            width: root.dockCardW
                            height: root.dockCardH
                            radius: 9
                            color: isDockHovered
                                ? Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 0.98)
                                : Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.92)
                            border.width: (isDockHovered || isCurrentLayout) ? 2 : 1
                            border.color: isDockHovered
                                ? root.colAccent
                                : (isCurrentLayout
                                    ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.60)
                                    : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.14))

                            Item {
                                id: miniInner
                                anchors.fill: parent
                                anchors.margins: 4

                                Repeater {
                                    model: lay.zones.length

                                    delegate: Rectangle {
                                        required property int index
                                        readonly property var zoneSpec: lay.zones[index]
                                        readonly property bool cellHit: isDockHovered
                                            && root.activeTarget !== null
                                            && root.activeTarget.zoneIdx === index
                                        readonly property real gap: 2
                                        readonly property real cw: (miniInner.width - ((lay.cols - 1) * gap)) / lay.cols
                                        readonly property real ch: (miniInner.height - ((lay.rows - 1) * gap)) / lay.rows

                                        x: zoneSpec.col * (cw + gap)
                                        y: zoneSpec.row * (ch + gap)
                                        width: (zoneSpec.cs * cw) + ((zoneSpec.cs - 1) * gap)
                                        height: (zoneSpec.rs * ch) + ((zoneSpec.rs - 1) * gap)
                                        radius: 3
                                        color: cellHit
                                            ? root.colAccent
                                            : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, isDockHovered ? 0.24 : 0.14)
                                        border.width: cellHit ? 0 : 0.75
                                        border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.20)
                                    }
                                }
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 2
                                radius: 4
                                width: badgeTxt.implicitWidth + 6
                                height: 13
                                color: isCurrentLayout
                                    ? root.colAccent
                                    : Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.88)

                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: lay.shortName
                                    color: isCurrentLayout ? root.colOnAccent : root.colText
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                }

                // Bottom Status & Hints Strip inside Top Dock
                Row {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14

                    Text {
                        text: root.activeTarget
                            ? root.activeTarget.label
                            : ("Active: " + root.layouts[root.activeLayoutIndex].name + (root.showFullGrid ? "  [GRID ON]" : ""))
                        color: root.activeTarget ? root.colAccent : root.colText
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "•  Shift: Full Grid  •  Scroll/R-Click: Layout  •  Space: Lock Grid  •  Esc: Cancel"
                        color: root.colSubtext
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. INTERACTIVE CONTROL HUB (Super + Z)
    // =========================================================================
    PanelWindow {
        id: hubWindow

        screen: root.resolveActiveScreen()
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypr-snap-zones-hub"
        WlrLayershell.keyboardFocus: root.hubOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: root.hubOpen ? null : emptyMask
        color: "transparent"
        visible: root.hubOpen || hubBackdrop.opacity > 0.01

        onVisibleChanged: {
            if (visible && root.hubOpen) hubKeyCatcher.forceActiveFocus();
        }

        Connections {
            target: root
            function onHubOpenChanged() {
                if (root.hubOpen) hubKeyCatcher.forceActiveFocus();
            }
        }

        Item {
            id: hubKeyCatcher
            anchors.fill: parent
            focus: root.hubOpen

            Keys.onEscapePressed: function(ev) { root.closeHub(); ev.accepted = true; }
            Keys.onLeftPressed: function(ev) { root.stepLayout(-1, false); ev.accepted = true; }
            Keys.onRightPressed: function(ev) { root.stepLayout(1, false); ev.accepted = true; }
            Keys.onSpacePressed: function(ev) {
                root.alwaysShowGrid = !root.alwaysShowGrid;
                root.savePrefs();
                ev.accepted = true;
            }
            Keys.onReturnPressed: function(ev) { root.closeHub(); ev.accepted = true; }
            Keys.onPressed: function(ev) {
                if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
                    root.snapActiveWindowToZone(ev.key - Qt.Key_0);
                    root.closeHub();
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_0) {
                    root.snapActiveWindowToZone(10);
                    root.closeHub();
                    ev.accepted = true;
                }
            }

            Rectangle {
                id: hubBackdrop
                anchors.fill: parent
                color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.72)
                opacity: root.hubOpen ? 1.0 : 0.0

                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.closeHub()
                }
            }

            Rectangle {
                id: hubCard
                anchors.centerIn: parent
                width: Math.min(820, parent.width - 80)
                height: hubCol.implicitHeight + 44
                radius: 20
                color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.96)
                border.width: 1.5
                border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.16)
                opacity: root.hubOpen ? 1.0 : 0.0
                scale: root.hubOpen ? 1.0 : 0.95

                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    id: hubCol
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Column {
                            spacing: 2
                            Text {
                                text: "Snap Zones — تقسيم الشاشة"
                                color: root.colText
                                font.family: "JetBrains Mono"
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }
                            Text {
                                text: "Drag to top bar or hold Shift • Zero-overlap auto-refit & swap enabled"
                                color: root.colSubtext
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            radius: 10
                            implicitWidth: gridToggleRow.implicitWidth + 20
                            implicitHeight: 34
                            color: root.alwaysShowGrid
                                ? root.colAccent
                                : Qt.rgba(root.colSurface1.r, root.colSurface1.g, root.colSurface1.b, 0.95)
                            border.width: 1
                            border.color: root.alwaysShowGrid
                                ? root.colAccent
                                : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)

                            Row {
                                id: gridToggleRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    text: root.alwaysShowGrid ? "● Always Grid on Drag: ON" : "○ Always Grid on Drag: OFF"
                                    color: root.alwaysShowGrid ? root.colOnAccent : root.colText
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.alwaysShowGrid = !root.alwaysShowGrid;
                                    root.savePrefs();
                                }
                            }
                        }
                    }

                    // 8 Preset Layout Selector Cards
                    Grid {
                        Layout.fillWidth: true
                        columns: 4
                        rowSpacing: 10
                        columnSpacing: 10

                        Repeater {
                            model: root.layouts.length

                            delegate: Rectangle {
                                required property int index
                                readonly property var lay: root.layouts[index]
                                readonly property bool selected: index === root.activeLayoutIndex

                                width: Math.floor((hubCol.width - 30) / 4)
                                height: 92
                                radius: 12
                                color: selected
                                    ? Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 0.98)
                                    : Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.90)
                                border.width: selected ? 2 : 1
                                border.color: selected
                                    ? root.colAccent
                                    : (cardHover.containsMouse
                                        ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.50)
                                        : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.12))

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    Item {
                                        id: hubMini
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Repeater {
                                            model: lay.zones.length
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property var zoneSpec: lay.zones[index]
                                                readonly property real g: 3
                                                readonly property real cw: (hubMini.width - ((lay.cols - 1) * g)) / lay.cols
                                                readonly property real ch: (hubMini.height - ((lay.rows - 1) * g)) / lay.rows

                                                x: zoneSpec.col * (cw + g)
                                                y: zoneSpec.row * (ch + g)
                                                width: (zoneSpec.cs * cw) + ((zoneSpec.cs - 1) * g)
                                                height: (zoneSpec.rs * ch) + ((zoneSpec.rs - 1) * g)
                                                radius: 4
                                                color: selected
                                                    ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.30)
                                                    : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.12)
                                                border.width: 1
                                                border.color: selected
                                                    ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.65)
                                                    : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: lay.name
                                        color: selected ? root.colAccent : root.colText
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 11
                                        font.weight: selected ? Font.Bold : Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: cardHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeLayoutIndex = index;
                                        root.savePrefs();
                                    }
                                }
                            }
                        }
                    }

                    // Interactive Click-to-Snap Preview of Active Layout
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 200
                        radius: 14
                        color: Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.82)
                        border.width: 1
                        border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.12)

                        Item {
                            id: interactivePreview
                            anchors.fill: parent
                            anchors.margins: 12

                            readonly property var curLay: root.layouts[root.activeLayoutIndex]

                            Repeater {
                                model: interactivePreview.curLay ? interactivePreview.curLay.zones.length : 0

                                delegate: Rectangle {
                                    required property int index
                                    readonly property var lay: interactivePreview.curLay
                                    readonly property var zoneSpec: lay.zones[index]
                                    readonly property real g: 6
                                    readonly property real cw: (interactivePreview.width - ((lay.cols - 1) * g)) / lay.cols
                                    readonly property real ch: (interactivePreview.height - ((lay.rows - 1) * g)) / lay.rows

                                    x: zoneSpec.col * (cw + g)
                                    y: zoneSpec.row * (ch + g)
                                    width: (zoneSpec.cs * cw) + ((zoneSpec.cs - 1) * g)
                                    height: (zoneSpec.rs * ch) + ((zoneSpec.rs - 1) * g)
                                    radius: 9
                                    color: zMouse.containsMouse
                                        ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.30)
                                        : Qt.rgba(root.colSurface1.r, root.colSurface1.g, root.colSurface1.b, 0.88)
                                    border.width: zMouse.containsMouse ? 2 : 1
                                    border.color: zMouse.containsMouse
                                        ? root.colAccent
                                        : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 2
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: String(index + 1)
                                            color: zMouse.containsMouse ? root.colAccent : root.colText
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 16
                                            font.weight: Font.Bold
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "Click / Key " + (index === 9 ? "0" : String(index + 1))
                                            color: root.colSubtext
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 10
                                        }
                                    }

                                    MouseArea {
                                        id: zMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.snapActiveWindowToZone(index + 1);
                                            root.closeHub();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Action Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            radius: 10
                            implicitHeight: 36
                            implicitWidth: autoTileTxt.implicitWidth + 24
                            color: autoTileMouse.containsMouse
                                ? root.colAccent
                                : Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.20)
                            border.width: 1
                            border.color: root.colAccent

                            Text {
                                id: autoTileTxt
                                anchors.centerIn: parent
                                text: "Auto-Tile Open Apps (Super+Shift+Z)"
                                color: autoTileMouse.containsMouse ? root.colOnAccent : root.colText
                                font.family: "JetBrains Mono"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: autoTileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeHub();
                                    root.autoTileWorkspace(false);
                                }
                            }
                        }

                        Rectangle {
                            radius: 10
                            implicitHeight: 36
                            implicitWidth: tileCurTxt.implicitWidth + 24
                            color: tileCurMouse.containsMouse
                                ? Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 1.0)
                                : Qt.rgba(root.colSurface1.r, root.colSurface1.g, root.colSurface1.b, 0.92)
                            border.width: 1
                            border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)

                            Text {
                                id: tileCurTxt
                                anchors.centerIn: parent
                                text: "Fill " + root.layouts[root.activeLayoutIndex].name
                                color: root.colText
                                font.family: "JetBrains Mono"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: tileCurMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeHub();
                                    root.autoTileWorkspace(true);
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "←/→ Layout • 1–0 Snap • Space Grid • Esc Close"
                            color: root.colSubtext
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. SUBTLE TOAST PILL (bottom-center, click-through)
    // =========================================================================
    PanelWindow {
        id: toastWindow

        screen: root.resolveActiveScreen()
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: 90

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypr-snap-zones-toast"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: emptyMask
        color: "transparent"
        visible: root.toastVisible || toastPill.opacity > 0.01

        Rectangle {
            id: toastPill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            radius: 14
            width: toastLabel.implicitWidth + 28
            height: 36
            color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.92)
            border.width: 1.5
            border.color: Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.70)
            opacity: root.toastVisible ? 1.0 : 0.0

            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Text {
                id: toastLabel
                anchors.centerIn: parent
                text: root.toastText
                color: root.colText
                font.family: "JetBrains Mono"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
    }
}
