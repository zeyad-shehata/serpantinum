import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool isOpen: false
    property bool holdMode: false
    property bool holdCancelled: false
    property string activeSubmap: ""
    property int selectedIndex: 0
    property var windowItems: []

    // Live MRU address list (always fresh even while overview is closed)
    property var mruAddresses: []
    property string suppressMruAddr: ""

    // Prevent stationary mouse cursor from hijacking keyboard selection on open
    property bool pointerArmed: false
    property real lastPointerX: -1
    property real lastPointerY: -1

    // Dynamic palette synced with Serpantinum / wallpaper colors (fallback: sleek Ubuntu dark)
    property color colBase: "#0d1117"
    property color colSurface0: "#1b2023"
    property color colSurface1: "#262b2e"
    property color colSurface2: "#303538"
    property color colText: "#dfe3e7"
    property color colSubtext: "#9aa5ae"
    property color colAccent: "#8ccff0"
    property color colDanger: "#ffb4ab"

    // Pending focus action (used when closing Exclusive keyboard layer so Hyprland releases grab first)
    property var pendingFocusItem: null

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        initSeedTimer.restart();
    }

    Timer {
        id: initSeedTimer
        interval: 250
        repeat: false
        onTriggered: {
            root.seedMruFromToplevels();
            root.rebuildWindows(false);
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

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
        function onReloadFailed(err) { Quickshell.inhibitReloadPopup(); }
    }

    // IPC interface: quickshell ipc -c ubuntu-overview call overview <toggle|open|close|next|prev|closeSelected|commit>
    IpcHandler {
        target: "overview"

        function toggle() {
            if (root.isOpen) {
                root.closeOverview();
            } else {
                root.openOverview(false);
            }
        }

        function open() {
            root.openOverview(false);
        }

        function close() {
            root.closeOverview();
        }

        function next() {
            if (!root.isOpen) {
                root.openOverview(true);
            } else {
                root.stepSelection(1);
            }
        }

        function prev() {
            if (!root.isOpen) {
                root.openOverview(false);
                if (root.windowItems.length > 0) {
                    root.selectedIndex = root.windowItems.length - 1;
                }
            } else {
                root.stepSelection(-1);
            }
        }

        function closeSelected() {
            if ((root.isOpen || root.holdMode) && root.windowItems.length > 0) {
                root.closeItem(root.selectedIndex);
            }
        }

        function commit() {
            if (root.isOpen || root.holdMode) {
                root.focusItem(root.selectedIndex);
            }
        }

        function debugState(): string {
            return JSON.stringify({
                isOpen: root.isOpen,
                holdMode: root.holdMode,
                selectedIndex: root.selectedIndex,
                activeSubmap: root.activeSubmap,
                mruAddresses: root.mruAddresses,
                items: root.windowItems.map(function(w) {
                    return { address: w.address, appClass: w.appClass, ws: w.workspaceName, isMinimized: w.isMinimized, rank: w.liveRank };
                })
            });
        }
    }

    function normalizeAddr(raw) {
        if (!raw) return "";
        let s = String(raw).trim().toLowerCase();
        if (s === "" || s === "0x0" || s === "0") return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    function recordMru(rawAddr) {
        let addr = normalizeAddr(rawAddr);
        if (addr === "") return;
        let next = [addr];
        for (let i = 0; i < root.mruAddresses.length; i++) {
            if (root.mruAddresses[i] !== addr) {
                next.push(root.mruAddresses[i]);
            }
        }
        root.mruAddresses = next;
    }

    function removeMru(rawAddr) {
        let addr = normalizeAddr(rawAddr);
        if (addr === "") return;
        let next = [];
        for (let i = 0; i < root.mruAddresses.length; i++) {
            if (root.mruAddresses[i] !== addr) {
                next.push(root.mruAddresses[i]);
            }
        }
        root.mruAddresses = next;
    }

    function seedMruFromToplevels() {
        let list = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        let entries = [];
        for (let i = 0; i < list.length; i++) {
            let t = list[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false) continue;
            let addr = normalizeAddr(t.address || ipc.address || "");
            if (addr === "") continue;
            let fOrder = (ipc.focusHistoryID !== undefined) ? Number(ipc.focusHistoryID) : (1000 + i);
            entries.push({ address: addr, focusOrder: fOrder });
        }
        entries.sort(function(a, b) { return a.focusOrder - b.focusOrder; });
        let merged = [];
        let seen = {};
        for (let i = 0; i < root.mruAddresses.length; i++) {
            let a = root.mruAddresses[i];
            if (!seen[a]) { seen[a] = true; merged.push(a); }
        }
        for (let i = 0; i < entries.length; i++) {
            let a = entries[i].address;
            if (!seen[a]) { seen[a] = true; merged.push(a); }
        }
        root.mruAddresses = merged;
    }

    function resolveIconPath(appClass) {
        if (!appClass || appClass === "") return "";
        try {
            let entry = DesktopEntries.heuristicLookup(appClass);
            if (entry && entry.icon) {
                let p = Quickshell.iconPath(entry.icon, true);
                if (p && p !== "") return p;
            }
        } catch (e) {}
        try {
            let direct = Quickshell.iconPath(appClass.toLowerCase(), true);
            if (direct && direct !== "") return direct;
        } catch (e) {}
        return "";
    }

    function rebuildWindows(preserveSelectionAddr) {
        let result = [];
        let list = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];

        let mruRank = {};
        for (let i = 0; i < root.mruAddresses.length; i++) {
            mruRank[root.mruAddresses[i]] = i;
        }

        let currentSelectedAddr = "";
        if (preserveSelectionAddr && root.selectedIndex >= 0 && root.selectedIndex < root.windowItems.length) {
            currentSelectedAddr = root.windowItems[root.selectedIndex].address;
        }

        for (let i = 0; i < list.length; i++) {
            let t = list[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false) continue;

            let addr = normalizeAddr(t.address || ipc.address || "");
            if (addr === "") continue;

            let appClass = String(ipc["class"] || ipc.initialClass || (t.wayland ? t.wayland.appId : "") || "Window");
            let title = String(t.title || ipc.title || appClass);

            let wsObj = t.workspace || ipc.workspace || null;
            let wsId = (wsObj && wsObj.id !== undefined) ? Number(wsObj.id) : 1;
            let wsName = (wsObj && wsObj.name) ? String(wsObj.name) : String(wsId);
            let isMinimized = (wsName === "special:minimized" || wsName.indexOf("special:") === 0);

            let ipcFocus = (ipc.focusHistoryID !== undefined) ? Number(ipc.focusHistoryID) : (1000 + i);
            let liveRank = (mruRank[addr] !== undefined) ? mruRank[addr] : (10000 + ipcFocus);
            let isActive = (mruRank[addr] === 0) || (root.mruAddresses.length === 0 && Boolean(t.activated || ipcFocus === 0));
            let fsMode = (ipc.fullscreen !== undefined) ? Number(ipc.fullscreen) : 0;

            let winW = (ipc.size && ipc.size.length >= 2 && ipc.size[0] > 0) ? Number(ipc.size[0]) : 1600;
            let winH = (ipc.size && ipc.size.length >= 2 && ipc.size[1] > 0) ? Number(ipc.size[1]) : 900;

            result.push({
                address: addr,
                appClass: appClass,
                title: title,
                workspaceId: wsId,
                workspaceName: wsName,
                workspaceBadge: isMinimized ? "Minimized" : ("WS " + wsName),
                isMinimized: isMinimized,
                isActive: isActive,
                fullscreen: fsMode,
                liveRank: liveRank,
                focusOrder: ipcFocus,
                aspect: Math.max(0.5, Math.min(2.4, winW / winH)),
                iconPath: resolveIconPath(appClass),
                waylandToplevel: t.wayland || null
            });
        }

        // Most recently focused first (index 0 = current window, index 1 = previous window; minimized at end)
        result.sort(function(a, b) {
            if (a.isMinimized !== b.isMinimized) return a.isMinimized ? 1 : -1;
            if (a.liveRank !== b.liveRank) return a.liveRank - b.liveRank;
            return a.focusOrder - b.focusOrder;
        });

        root.windowItems = result;

        if (currentSelectedAddr !== "") {
            let found = -1;
            for (let i = 0; i < result.length; i++) {
                if (result[i].address === currentSelectedAddr) {
                    found = i;
                    break;
                }
            }
            if (found >= 0) {
                root.selectedIndex = found;
                return;
            }
        }

        if (root.selectedIndex >= result.length) {
            root.selectedIndex = Math.max(0, result.length - 1);
        }
    }

    function openOverview(selectSecond) {
        revealTimer.stop();
        root.holdMode = false;
        root.holdCancelled = false;
        root.pointerArmed = false;
        root.lastPointerX = -1;
        root.lastPointerY = -1;
        Hyprland.refreshToplevels();
        rebuildWindows(false);
        if (selectSecond && root.windowItems.length >= 2) {
            root.selectedIndex = 1;
        } else {
            root.selectedIndex = 0;
        }
        root.isOpen = true;
        refreshAfterOpenTimer.restart();
    }

    function closeOverview() {
        revealTimer.stop();
        root.isOpen = false;
        root.holdMode = false;
        root.holdCancelled = false;
        root.pointerArmed = false;
    }

    // Hold-and-release switcher entry (triggered synchronously via Hyprland submap events)
    function startHoldSwitch(delta) {
        root.holdCancelled = false;
        root.pointerArmed = false;
        root.lastPointerX = -1;
        root.lastPointerY = -1;

        if (!root.holdMode) {
            if (!root.isOpen) {
                rebuildWindows(false);
            }
            root.holdMode = true;
            let n = root.windowItems.length;
            if (n === 0) {
                root.selectedIndex = 0;
            } else if (delta > 0) {
                root.selectedIndex = (n >= 2) ? 1 : 0;
            } else {
                root.selectedIndex = n - 1;
            }

            if (root.isOpen) {
                // Already visible from Super-tap overview
                revealTimer.stop();
            } else {
                // Brief 115ms delay: quick tap switches immediately with zero visual flash;
                // holding modifier (or pressing Tab/Arrows again) reveals the live preview grid.
                revealTimer.restart();
            }
            Hyprland.refreshToplevels();
        } else {
            // Subsequent step while holding modifier -> show overlay immediately if still hidden
            if (!root.isOpen) {
                revealTimer.stop();
                root.isOpen = true;
            }
            stepSelection(delta);
        }
    }

    function stepHoldGrid(dx, dy) {
        if (!root.holdMode) {
            startHoldSwitch(1);
            return;
        }
        if (!root.isOpen) {
            revealTimer.stop();
            root.isOpen = true;
        }
        moveGrid(dx, dy, overlayWindow.gridCols);
    }

    function cancelHoldSwitch() {
        revealTimer.stop();
        root.holdCancelled = true;
        root.holdMode = false;
        root.isOpen = false;
        root.pointerArmed = false;
    }

    function commitHoldSwitch() {
        revealTimer.stop();
        if (!root.holdMode) return;
        let shouldFocus = !root.holdCancelled;
        let targetIdx = root.selectedIndex;
        root.holdMode = false;
        root.holdCancelled = false;
        root.isOpen = false;
        root.pointerArmed = false;
        if (shouldFocus && root.windowItems.length > 0) {
            focusItem(targetIdx);
        }
    }

    function stepSelection(delta) {
        let n = root.windowItems.length;
        if (n <= 0) return;
        root.selectedIndex = ((root.selectedIndex + delta) % n + n) % n;
    }

    function moveGrid(dx, dy, cols) {
        let n = root.windowItems.length;
        if (n <= 0) return;
        let cur = root.selectedIndex;
        let next = cur;
        if (dx !== 0) {
            next = ((cur + dx) % n + n) % n;
        } else if (dy !== 0) {
            let candidate = cur + dy * cols;
            if (candidate >= 0 && candidate < n) {
                next = candidate;
            } else if (dy > 0) {
                next = n - 1;
            } else {
                next = 0;
            }
        }
        root.selectedIndex = next;
    }

    function executeFocus(item) {
        if (!item) return;

        let targetWsId = item.workspaceId;
        if (item.isMinimized) {
            let curWs = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                ? Hyprland.focusedWorkspace.id
                : 1;
            targetWsId = curWs;
            Hyprland.dispatch("movetoworkspacesilent " + curWs + ",address:" + item.address);
        }

        // If another window on the target workspace is maximized/fullscreen and target is floating,
        // drop its fullscreen overlay so the target floating window visibly rises to the front.
        if (item.fullscreen === 0) {
            for (let i = 0; i < root.windowItems.length; i++) {
                let other = root.windowItems[i];
                if (other.address !== item.address && !other.isMinimized && other.workspaceId === targetWsId && other.fullscreen > 0) {
                    root.suppressMruAddr = other.address;
                    suppressMruTimer.restart();
                    Hyprland.dispatch("focuswindow address:" + other.address);
                    Hyprland.dispatch(other.fullscreen === 2 ? "fullscreen 0" : "fullscreen 1");
                    break;
                }
            }
        }

        Hyprland.dispatch("focuswindow address:" + item.address);
        Hyprland.dispatch("bringactivetotop");
        Hyprland.dispatch("alterzorder top,address:" + item.address);
        recordMru(item.address);
    }

    function focusItem(idx) {
        let wasHold = root.holdMode;
        let hadExclusive = root.isOpen && !root.holdMode;
        if (idx < 0 || idx >= root.windowItems.length) {
            closeOverview();
            if (wasHold) {
                Hyprland.dispatch("submap sw_cancel");
            }
            return;
        }
        let item = root.windowItems[idx];
        closeOverview();

        if (wasHold) {
            // Keep Super/Alt release from firing global Super-tap overview
            Hyprland.dispatch("submap sw_cancel");
        }

        if (hadExclusive) {
            // Wait 1 Wayland commit so Hyprland drops WlrKeyboardFocus.Exclusive before focusing target
            root.pendingFocusItem = item;
            deferredFocusTimer.restart();
        } else {
            executeFocus(item);
        }
    }

    Timer {
        id: deferredFocusTimer
        interval: 45
        repeat: false
        onTriggered: {
            let item = root.pendingFocusItem;
            root.pendingFocusItem = null;
            if (item) {
                root.executeFocus(item);
            }
        }
    }

    function closeItem(idx) {
        if (idx < 0 || idx >= root.windowItems.length) return;
        let item = root.windowItems[idx];
        Hyprland.dispatch("closewindow address:" + item.address);
        refreshAfterCloseTimer.restart();
    }

    Timer {
        id: suppressMruTimer
        interval: 250
        repeat: false
        onTriggered: {
            root.suppressMruAddr = "";
        }
    }

    Timer {
        id: revealTimer
        interval: 115
        repeat: false
        onTriggered: {
            if (root.holdMode && !root.holdCancelled) {
                root.isOpen = true;
            }
        }
    }

    Timer {
        id: refreshAfterOpenTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.isOpen) {
                root.rebuildWindows(true);
            }
        }
    }

    Timer {
        id: refreshAfterCloseTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (root.isOpen || root.holdMode) {
                Hyprland.refreshToplevels();
                root.rebuildWindows(true);
                if (root.windowItems.length === 0) {
                    root.closeOverview();
                }
            }
        }
    }

    Timer {
        id: backgroundRefreshTimer
        interval: 90
        repeat: false
        onTriggered: {
            Hyprland.refreshToplevels();
            if (root.isOpen) {
                root.rebuildWindows(true);
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            let name = event.name;
            let data = String(event.data || "").trim();

            if (name === "submap") {
                root.activeSubmap = data;
                if (data === "" || data === "reset") {
                    if (root.holdMode) {
                        root.commitHoldSwitch();
                    } else {
                        root.holdCancelled = false;
                    }
                    return;
                }
                if (data === "sw_cancel") {
                    root.cancelHoldSwitch();
                    return;
                }
                if (data.indexOf("sw_s_") === 0 || data.indexOf("sw_a_") === 0) {
                    let action = data.substring(5); // n1, n2, p1, p2, l1, l2, r1, r2, u1, u2, d1, d2
                    let kind = action.length > 0 ? action.charAt(0) : "n";
                    if (kind === "n") {
                        root.startHoldSwitch(1);
                    } else if (kind === "p") {
                        root.startHoldSwitch(-1);
                    } else if (kind === "r") {
                        root.stepHoldGrid(1, 0);
                    } else if (kind === "l") {
                        root.stepHoldGrid(-1, 0);
                    } else if (kind === "d") {
                        root.stepHoldGrid(0, 1);
                    } else if (kind === "u") {
                        root.stepHoldGrid(0, -1);
                    }
                    return;
                }
                return;
            }

            if (name === "activewindowv2") {
                let norm = root.normalizeAddr(data);
                if (norm !== "" && !root.holdMode && norm !== root.suppressMruAddr) {
                    root.recordMru(norm);
                    backgroundRefreshTimer.restart();
                }
                return;
            }

            if (name === "closewindow") {
                if (data !== "") {
                    root.removeMru(data);
                }
                backgroundRefreshTimer.restart();
                return;
            }

            if (name === "openwindow" || name === "windowtitle" || name === "windowtitlev2" || name === "movewindow" || name === "movewindowv2" || name === "fullscreen") {
                backgroundRefreshTimer.restart();
            }
        }
    }

    PanelWindow {
        id: overlayWindow

        screen: {
            let focused = Hyprland.focusedMonitor;
            if (focused && Quickshell.screens) {
                for (let i = 0; i < Quickshell.screens.length; i++) {
                    if (Quickshell.screens[i].name === focused.name) {
                        return Quickshell.screens[i];
                    }
                }
            }
            return Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ubuntu-overview"
        WlrLayershell.keyboardFocus: (root.isOpen && !root.holdMode) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: root.isOpen || backdrop.opacity > 0.01

        onVisibleChanged: {
            if (visible && root.isOpen) {
                keyCatcher.forceActiveFocus();
            }
        }

        Connections {
            target: root
            function onIsOpenChanged() {
                if (root.isOpen) {
                    keyCatcher.forceActiveFocus();
                }
            }
        }

        readonly property int itemCount: root.windowItems.length
        readonly property int gridCols: {
            if (itemCount <= 1) return 1;
            if (itemCount === 2) return 2;
            if (itemCount === 3) return 3;
            if (itemCount === 4) return 2;
            if (itemCount <= 9) return 3;
            return 4;
        }
        readonly property int gridRows: Math.max(1, Math.ceil(itemCount / gridCols))

        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: root.isOpen

            Keys.onTabPressed: function(event) {
                root.stepSelection(1);
                event.accepted = true;
            }
            Keys.onBacktabPressed: function(event) {
                root.stepSelection(-1);
                event.accepted = true;
            }
            Keys.onRightPressed: function(event) {
                root.moveGrid(1, 0, overlayWindow.gridCols);
                event.accepted = true;
            }
            Keys.onLeftPressed: function(event) {
                root.moveGrid(-1, 0, overlayWindow.gridCols);
                event.accepted = true;
            }
            Keys.onDownPressed: function(event) {
                root.moveGrid(0, 1, overlayWindow.gridCols);
                event.accepted = true;
            }
            Keys.onUpPressed: function(event) {
                root.moveGrid(0, -1, overlayWindow.gridCols);
                event.accepted = true;
            }
            Keys.onReturnPressed: function(event) {
                root.focusItem(root.selectedIndex);
                event.accepted = true;
            }
            Keys.onEnterPressed: function(event) {
                root.focusItem(root.selectedIndex);
                event.accepted = true;
            }
            Keys.onSpacePressed: function(event) {
                root.focusItem(root.selectedIndex);
                event.accepted = true;
            }
            Keys.onEscapePressed: function(event) {
                if (root.holdMode) {
                    root.cancelHoldSwitch();
                    Hyprland.dispatch("submap sw_cancel");
                } else {
                    root.closeOverview();
                }
                event.accepted = true;
            }
            Keys.onDeletePressed: function(event) {
                root.closeItem(root.selectedIndex);
                event.accepted = true;
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_W && (event.modifiers & Qt.ControlModifier)) {
                    root.closeItem(root.selectedIndex);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Q && (event.modifiers & Qt.ControlModifier)) {
                    root.closeOverview();
                    event.accepted = true;
                }
            }

            // Fullscreen dimmed backdrop
            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.80)
                opacity: root.isOpen ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.holdMode) {
                            root.cancelHoldSwitch();
                            Hyprland.dispatch("submap sw_cancel");
                        } else {
                            root.closeOverview();
                        }
                    }
                }
            }

            // Main content container with subtle zoom animation
            Item {
                id: stage
                anchors.fill: parent
                anchors.margins: 44
                opacity: root.isOpen ? 1.0 : 0.0
                scale: root.isOpen ? 1.0 : 0.96

                Behavior on opacity {
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }

                // Top header bar
                RowLayout {
                    id: headerBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 44
                    spacing: 12

                    Rectangle {
                        radius: 14
                        color: Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.88)
                        border.width: 1
                        border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.10)
                        implicitHeight: 36
                        implicitWidth: headerTitleRow.implicitWidth + 28

                        RowLayout {
                            id: headerTitleRow
                            anchors.centerIn: parent
                            spacing: 10

                            Text {
                                text: root.holdMode ? "Switch Window" : "Open Windows"
                                color: root.colText
                                font.family: "JetBrains Mono"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                radius: 9
                                color: Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.22)
                                implicitWidth: countTxt.implicitWidth + 14
                                implicitHeight: 22

                                Text {
                                    id: countTxt
                                    anchors.centerIn: parent
                                    text: String(overlayWindow.itemCount)
                                    color: root.colAccent
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Keyboard hints pill
                    Rectangle {
                        radius: 14
                        color: Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.82)
                        border.width: 1
                        border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.08)
                        implicitHeight: 36
                        implicitWidth: hintsRow.implicitWidth + 24

                        RowLayout {
                            id: hintsRow
                            anchors.centerIn: parent
                            spacing: 14

                            Repeater {
                                model: root.holdMode ? [
                                    { key: "Tab", label: "Next" },
                                    { key: "Release", label: "Open" },
                                    { key: "Del", label: "Close" },
                                    { key: "Esc", label: "Cancel" }
                                ] : [
                                    { key: "Tab", label: "Switch" },
                                    { key: "Enter", label: "Open" },
                                    { key: "Del", label: "Close" },
                                    { key: "Esc", label: "Exit" }
                                ]
                                delegate: Row {
                                    spacing: 6
                                    Rectangle {
                                        radius: 6
                                        color: Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 0.9)
                                        width: kTxt.implicitWidth + 12
                                        height: 22
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            id: kTxt
                                            anchors.centerIn: parent
                                            text: modelData.key
                                            color: root.colAccent
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                    Text {
                                        text: modelData.label
                                        color: root.colSubtext
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty state
                Rectangle {
                    visible: overlayWindow.itemCount === 0
                    anchors.centerIn: parent
                    width: 360
                    height: 110
                    radius: 18
                    color: Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.12)

                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No Running Windows"
                            color: root.colText
                            font.family: "JetBrains Mono"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Press Super + A to open Applications"
                            color: root.colSubtext
                            font.family: "JetBrains Mono"
                            font.pixelSize: 12
                        }
                    }
                }

                // Windows Grid Area
                Item {
                    id: gridArea
                    visible: overlayWindow.itemCount > 0
                    anchors.top: headerBar.bottom
                    anchors.topMargin: 24
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    readonly property int spacing: 22
                    readonly property real maxCardW: Math.min(580, (width - spacing * (overlayWindow.gridCols - 1)) / overlayWindow.gridCols)
                    readonly property real maxCardH: Math.min(390, (height - spacing * (overlayWindow.gridRows - 1)) / overlayWindow.gridRows)
                    readonly property real cardW: Math.max(220, Math.min(maxCardW, maxCardH * 1.55))
                    readonly property real cardH: Math.max(165, Math.min(maxCardH, cardW / 1.48))

                    Grid {
                        id: windowsGrid
                        anchors.centerIn: parent
                        columns: overlayWindow.gridCols
                        rowSpacing: gridArea.spacing
                        columnSpacing: gridArea.spacing

                        Repeater {
                            model: root.windowItems

                            delegate: Item {
                                id: cardWrapper
                                required property var modelData
                                required property int index

                                width: gridArea.cardW
                                height: gridArea.cardH

                                readonly property bool isSelected: index === root.selectedIndex
                                readonly property bool isHovered: cardMouse.containsMouse

                                Rectangle {
                                    id: card
                                    anchors.fill: parent
                                    radius: 16
                                    color: Qt.rgba(root.colSurface0.r, root.colSurface0.g, root.colSurface0.b, 0.92)
                                    border.width: cardWrapper.isSelected ? 3 : 1
                                    border.color: cardWrapper.isSelected
                                        ? root.colAccent
                                        : (cardWrapper.isHovered
                                            ? Qt.rgba(root.colAccent.r, root.colAccent.g, root.colAccent.b, 0.55)
                                            : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.12))
                                    scale: cardWrapper.isSelected ? 1.03 : (cardWrapper.isHovered ? 1.015 : 1.0)
                                    clip: true

                                    Behavior on scale {
                                        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on border.color {
                                        ColorAnimation { duration: 110 }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        // Live window preview container
                                        Rectangle {
                                            id: previewBox
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 10
                                            color: Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.75)
                                            clip: true

                                            ScreencopyView {
                                                id: preview
                                                anchors.centerIn: parent
                                                captureSource: cardWrapper.modelData.waylandToplevel
                                                live: root.isOpen && cardWrapper.modelData.waylandToplevel !== null
                                                paintCursor: false
                                                constraintSize: Qt.size(Math.max(64, Math.round(previewBox.width)), Math.max(64, Math.round(previewBox.height)))
                                                visible: hasContent && cardWrapper.modelData.waylandToplevel !== null
                                            }

                                            // Fallback when window is minimized / has no screencopy frame
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 10
                                                visible: !preview.visible

                                                Image {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 56
                                                    height: 56
                                                    source: cardWrapper.modelData.iconPath
                                                    visible: cardWrapper.modelData.iconPath !== ""
                                                    smooth: true
                                                    mipmap: true
                                                }

                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: cardWrapper.modelData.appClass
                                                    color: root.colSubtext
                                                    font.family: "JetBrains Mono"
                                                    font.pixelSize: 13
                                                    font.weight: Font.Medium
                                                }
                                            }

                                            // Workspace badge (top-left)
                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.left: parent.left
                                                anchors.margins: 8
                                                radius: 8
                                                color: cardWrapper.modelData.isMinimized
                                                    ? Qt.rgba(root.colDanger.r, root.colDanger.g, root.colDanger.b, 0.22)
                                                    : Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.78)
                                                border.width: 1
                                                border.color: cardWrapper.modelData.isMinimized
                                                    ? Qt.rgba(root.colDanger.r, root.colDanger.g, root.colDanger.b, 0.45)
                                                    : Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.14)
                                                width: wsTxt.implicitWidth + 14
                                                height: 22

                                                Text {
                                                    id: wsTxt
                                                    anchors.centerIn: parent
                                                    text: cardWrapper.modelData.workspaceBadge
                                                    color: cardWrapper.modelData.isMinimized ? root.colDanger : root.colText
                                                    font.family: "JetBrains Mono"
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            // Close window button (top-right, visible on hover or selection)
                                            Rectangle {
                                                id: closeBtn
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 8
                                                width: 26
                                                height: 26
                                                radius: 13
                                                visible: cardWrapper.isHovered || cardWrapper.isSelected
                                                color: closeMouse.containsMouse
                                                    ? root.colDanger
                                                    : Qt.rgba(root.colBase.r, root.colBase.g, root.colBase.b, 0.82)
                                                border.width: 1
                                                border.color: Qt.rgba(root.colText.r, root.colText.g, root.colText.b, 0.18)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "×"
                                                    color: closeMouse.containsMouse ? root.colBase : root.colText
                                                    font.pixelSize: 15
                                                    font.weight: Font.Bold
                                                }

                                                MouseArea {
                                                    id: closeMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: function(mouse) {
                                                        mouse.accepted = true;
                                                        root.closeItem(cardWrapper.index);
                                                    }
                                                }
                                            }
                                        }

                                        // Bottom title bar (app icon + window title)
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            spacing: 8

                                            Image {
                                                Layout.preferredWidth: 20
                                                Layout.preferredHeight: 20
                                                source: cardWrapper.modelData.iconPath
                                                visible: cardWrapper.modelData.iconPath !== ""
                                                smooth: true
                                                mipmap: true
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: cardWrapper.modelData.title
                                                elide: Text.ElideRight
                                                color: cardWrapper.isSelected ? root.colAccent : root.colText
                                                font.family: "JetBrains Mono"
                                                font.pixelSize: 12
                                                font.weight: cardWrapper.isSelected ? Font.Bold : Font.Medium
                                            }

                                            Rectangle {
                                                visible: cardWrapper.modelData.isActive
                                                width: 7
                                                height: 7
                                                radius: 4
                                                color: root.colAccent
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        z: -1
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onPositionChanged: function(mouse) {
                                            let pt = cardMouse.mapToItem(stage, mouse.x, mouse.y);
                                            if (root.lastPointerX < 0) {
                                                root.lastPointerX = pt.x;
                                                root.lastPointerY = pt.y;
                                                return;
                                            }
                                            if (!root.pointerArmed) {
                                                let dx = pt.x - root.lastPointerX;
                                                let dy = pt.y - root.lastPointerY;
                                                if (dx * dx + dy * dy >= 16) {
                                                    root.pointerArmed = true;
                                                }
                                            }
                                            if (root.pointerArmed) {
                                                root.selectedIndex = cardWrapper.index;
                                            }
                                        }
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.MiddleButton) {
                                                root.closeItem(cardWrapper.index);
                                            } else {
                                                root.focusItem(cardWrapper.index);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
