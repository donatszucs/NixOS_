// Workspaces — uses Hyprland IPC via Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Io

import "../elements"

ModuleButton {
    id: root
    property string screenName: ""
    property string displayMode: "all"

    signal requestContextMenu(var windowData, var globalPos)
    signal requestPreview(var windowData, var globalPos)
    signal dismissPreview(string address)

    // ── Shadow configuration ─────────────────────────────────────────
    property bool shadowEnabled: true
    property real shadowBlur: 1.0
    property real shadowVerticalOffset: 3
    property real shadowHorizontalOffset: 0
    property real contactShadowOpacity: 0.5
    property real contactShadowBlur: 4
    property real contactShadowSpread: 0.5
    property real contactShadowVerticalOffset: 1
    property real contactShadowHorizontalOffset: 0

    clip: false

    color: Qt.rgba(Theme.palette("dark").base.r, Theme.palette("dark").base.g, Theme.palette("dark").base.b, Theme.moduleOpacity)

    radius: Theme.moduleEdgeRadius + 2
    property int overlay: 4
    property int activeDragCount: 0
    z: activeDragCount > 0 ? 100 : 0

    anchors.topMargin: 4
    implicitHeight: Theme.moduleHeight - 4

    property var activeSpecialWorkspaces: ({})

    function getCurrentWorkspace() {
        var mons = Hyprland.monitors.values;
        for (var i = 0; i < mons.length; i++) {
            if (mons[i].name === root.screenName && mons[i].activeWorkspace) {
                return mons[i].activeWorkspace;
            }
        }
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace) {
            return Hyprland.focusedMonitor.activeWorkspace;
        }
        return null;
    }

    property alias workspacesRow: workspacesRow

    function findDropWorkspaceButton(windowPoint) {
        var modules = [];
        if (root.parent && root.parent.children) {
            for (var i = 0; i < root.parent.children.length; i++) {
                var child = root.parent.children[i];
                if (child && child.workspacesRow) {
                    modules.push(child);
                }
            }
        }
        if (modules.indexOf(root) === -1) {
            modules.push(root);
        }

        for (var m = 0; m < modules.length; m++) {
            var mod = modules[m];
            var row = mod.workspacesRow;
            if (!row || !row.children) continue;
            for (var b = 0; b < row.children.length; b++) {
                var btn = row.children[b];
                if (btn && btn.visible && (btn.isEmptyWorkspace !== undefined || btn.isOtherWorkspace !== undefined)) {
                    var localPt = btn.mapFromItem(null, windowPoint.x, windowPoint.y);
                    if (localPt.x >= 0 && localPt.x <= btn.width && localPt.y >= 0 && localPt.y <= btn.height) {
                        return btn;
                    }
                }
            }
        }
        return null;
    }

    function toggleSpecial(specName) {
        var fullName = "special:" + specName;
        var activeOn = "";
        for (var mon in root.activeSpecialWorkspaces) {
            if (root.activeSpecialWorkspaces[mon] === fullName) {
                activeOn = mon;
                break;
            }
        }

        if (activeOn !== "") {
            Hyprland.dispatch("hl.dsp.focus({ monitor = '" + activeOn + "' })");
            Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + specName + "')");
        } else {
            if (root.screenName && root.screenName !== "") {
                Hyprland.dispatch("hl.dsp.focus({ monitor = '" + root.screenName + "' })");
            }
            Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + specName + "')");
        }
    }

    Process {
        id: monitorsInitProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = JSON.parse(text.trim());
                    var newState = {};
                    for (var i = 0; i < out.length; i++) {
                        if (out[i].specialWorkspace && out[i].specialWorkspace.name !== "") {
                            newState[out[i].name] = out[i].specialWorkspace.name;
                        }
                    }
                    root.activeSpecialWorkspaces = newState;
                } catch(e) {}
            }
        }
    }

    Component.onCompleted: {
        monitorsInitProc.running = true;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial") {
                var parts = event.data.split(",");
                var ws = parts[0];
                var mon = parts.length > 1 ? parts[1] : "";
                var newState = Object.assign({}, root.activeSpecialWorkspaces);
                if (ws === "") {
                    delete newState[mon];
                } else {
                    newState[mon] = ws.indexOf("special:") === 0 ? ws : "special:" + ws;
                }
                root.activeSpecialWorkspaces = newState;
            }
        }
    }

    // Only workspaces whose monitor name matches this bar's screen
    readonly property var monitorWorkspaces: {
        var all = Hyprland.workspaces.values
        var out = []
        var others = []
        var special = []
        
        for (var i = 0; i < all.length; i++) {
            var isSpecial = all[i].name && all[i].name.indexOf("special:") === 0
            
            if (isSpecial) {
                var isActiveSpecial = false;
                for (var monName in root.activeSpecialWorkspaces) {
                    if (root.activeSpecialWorkspaces[monName] === all[i].name) {
                        isActiveSpecial = true;
                        break;
                    }
                }
                
                // Only visible when open/active
                if (!isActiveSpecial) {
                    continue;
                }

                special.push(all[i]);
                continue;
            }

            if (all[i].monitor && all[i].monitor.name === screenName)
                out.push(all[i])
            else 
                others.push(all[i])
        }

        out.sort(function(a, b) {
            return (a.id || 0) - (b.id || 0);
        });

        others.sort(function(a, b) {
            return (a.id || 0) - (b.id || 0);
        });

        special.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "");
        });

        return { workspaces: out, others: others, special: special }
    }

    implicitWidth: {
        if (displayMode === "other" && monitorWorkspaces.others.length === 0) return 0;
        if (displayMode === "special" && monitorWorkspaces.special.length === 0) return 0;
        return workspacesRow.implicitWidth + 2 * overlay;
    }

    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
    }

    RowLayout {
        id: workspacesRow
        anchors.centerIn: parent
        spacing: root.overlay - 1

        Repeater {
            model: (root.displayMode === "all" || root.displayMode === "monitor") ? root.monitorWorkspaces.workspaces : []
            delegate: WorkspaceButton {
                isOtherWorkspace: false
                isLastInGroup: false
            }
        }

        WorkspaceButton {
            visible: root.displayMode === "all" || root.displayMode === "monitor"
            isEmptyWorkspace: true
            modelData: null
            index: -1
            isLastInGroup: true
        }

        Rectangle {
            visible: root.displayMode === "all" && root.monitorWorkspaces.others.length > 0
            width: root.overlay
            height: 1
            color: "transparent"
        }

        Repeater {
            model: (root.displayMode === "all" || root.displayMode === "other") ? root.monitorWorkspaces.others : []
            delegate: WorkspaceButton {
                isOtherWorkspace: true
                isLastInGroup: index === root.monitorWorkspaces.others.length - 1
            }
        }

        Repeater {
            model: (root.displayMode === "all" || root.displayMode === "special") ? root.monitorWorkspaces.special : []
            delegate: WorkspaceButton {
                isOtherWorkspace: false
                isLastInGroup: index === root.monitorWorkspaces.special.length - 1
            }
        }
    }

    component WorkspaceButton : ListButton {
        id: control
        required property var modelData
        required property int index
        property bool isOtherWorkspace: false
        property bool isLastInGroup: false
        property bool isEmptyWorkspace: false

        property int activeDragCount: 0
        z: activeDragCount > 0 ? 99 : 0

        property bool showApps: !isEmptyWorkspace
        property bool hasApps: !isEmptyWorkspace && modelData !== null && modelData.toplevels && modelData.toplevels.values.length > 0

        readonly property bool isSpecial: modelData !== null && modelData.name && modelData.name.indexOf("special:") === 0

        readonly property bool isSpecialActive: isSpecial && (function() {
            for (var m in root.activeSpecialWorkspaces) {
                if (root.activeSpecialWorkspaces[m] === modelData.name) return true;
            }
            return false;
        })()

        readonly property bool active: !isEmptyWorkspace && (
            isSpecial ? isSpecialActive : (
                Hyprland.focusedMonitor !== null &&
                Hyprland.focusedMonitor.activeWorkspace !== null &&
                Hyprland.focusedMonitor.activeWorkspace.id === modelData.id
            )
        )

        readonly property bool isEmpty: isEmptyWorkspace || (!hasApps && !isSpecial)
        readonly property bool hasBigLeftRadius: !isSpecial && index === 0
        readonly property bool hasBigRightRadius: !isSpecial && isLastInGroup

        implicitHeight: root.implicitHeight - 2 * root.overlay
        implicitWidth: {
            if (isEmptyWorkspace) return implicitHeight;
            if (isSpecial) return Math.max(implicitHeight, appsRow.implicitWidth + leftPadding + rightPadding);
            return (hasApps && showApps)
                ? Math.max(implicitHeight, 24 + leftPadding + appsRow.implicitWidth + rightPadding)
                : implicitHeight;
        }

        iconOnly: isEmptyWorkspace
        iconBayWidth: isSpecial ? 0 : 24
        iconOffsetX: (isEmpty && hasBigRightRadius && !hasBigLeftRadius) ? -1 : 0
        filletRadius: 5
        leftPadding: isSpecial ? 6 : 7
        rightPadding: isSpecial ? 6 : 7
        icon: isEmptyWorkspace ? "" : (isSpecial ? "" : (modelData ? modelData.name : ""))
        iconSize: Theme.fontSize
        iconHoverScale: 1.0
        highlighted: active
        fillOnHover: false
        variant: active ? "light" : "neutral"
        cursorShape: Qt.PointingHandCursor
        clip: false

        shadowEnabled: root.shadowEnabled
        shadowBlur: root.shadowBlur
        shadowVerticalOffset: root.shadowVerticalOffset
        shadowHorizontalOffset: root.shadowHorizontalOffset
        contactShadowOpacity: root.contactShadowOpacity
        contactShadowBlur: root.contactShadowBlur
        contactShadowSpread: root.contactShadowSpread
        contactShadowVerticalOffset: root.contactShadowVerticalOffset
        contactShadowHorizontalOffset: root.contactShadowHorizontalOffset

        topLeftRadius: isSpecial ? Theme.moduleEdgeRadius : (index === 0 ? Theme.moduleEdgeRadius : 5)
        bottomLeftRadius: isSpecial ? Theme.moduleEdgeRadius : (index === 0 ? Theme.moduleEdgeRadius : 5)
        topRightRadius: isSpecial ? Theme.moduleEdgeRadius : (isLastInGroup ? Theme.moduleEdgeRadius : 5)
        bottomRightRadius: isSpecial ? Theme.moduleEdgeRadius : (isLastInGroup ? Theme.moduleEdgeRadius : 5)

        onClicked: {
            if (control.isSpecial) {
                var specName = modelData.name.replace(/^special:/, "");
                root.toggleSpecial(specName);
            } else {
                var targetId = isEmptyWorkspace ? 'empty' : modelData.id;
                Hyprland.dispatch("hl.dsp.focus({ workspace = '" + targetId + "' })")
            }
        }

        property bool isSpawned: false
        transformOrigin: Item.Center
        scale: isSpawned ? (!control.enabled ? 1.0 : (control.pressed ? 0.90 : (control.hovered ? 0.96 : 1.0))) : 0
        Component.onCompleted: isSpawned = true

        Behavior on scale {
            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }

        content: RowLayout {
            id: appsRow
            visible: control.hasApps && control.showApps
            spacing: 5
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

            Repeater {
                model: (control.hasApps && control.showApps) ? control.modelData.toplevels.values : null
                delegate: WorkspaceAppIcon {
                    workspaceBtn: control
                }
            }
        }
    }

    component WorkspaceAppIcon : Item {
        id: dragContainer
        
        required property var modelData
        property var workspaceBtn
        
        z: windowIcon.isDragging ? 99 : 0
        
        implicitWidth: windowIcon.width
        implicitHeight: Theme.moduleHeight - 20
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        visible: windowIcon.appId !== ""

        scale: 0
        Component.onCompleted: {
            scale = 1
        }
        
        Behavior on scale {
            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutBack }
        }

        Image {
            id: windowIcon
            
            x: 0
            y: 0
            
            property string address: String(modelData.address)
            property bool isDragging: false

            opacity: isDragging ? 0.85 : 1.0
            scale: isDragging ? 1.15 : 1.0

            height: Theme.moduleHeight - 20
            property real imgAspect: (implicitWidth > 0 && implicitHeight > 0) ? (implicitWidth / implicitHeight) : 1.0
            width: Math.max(1, Math.round(height * imgAspect))

            fillMode: Image.PreserveAspectFit
            asynchronous: true
            mipmap: true

            property bool isSystemIcon: String(source).indexOf("image://icon/") === 0
            sourceSize: isSystemIcon ? Qt.size(128, 128) : Qt.size(0, 0)

            readonly property string appId: {
                if (modelData.wayland && modelData.wayland.appId !== "") return modelData.wayland.appId;
                if (modelData.x11 && modelData.x11.appId !== "") return modelData.x11.appId;
                return "";
            }
            
            readonly property bool isSteam: appId.toLowerCase().indexOf("steam_app_") === 0
            readonly property string steamId: isSteam ? appId.substring(10) : ""
            property string steamImagePath: ""

            readonly property string resolvedIcon: {
                if (appId === "") return ""
                else if (isSteam) 
                {
                    steamIconProc.exec([
                        "bash", 
                        Quickshell.env("HOME") + "/.config/quickshell/scripts/SteamIcon/SteamIconSearch.sh", 
                        "/home/doni/.steam/root/appcache/librarycache/" + steamId
                    ]);
                    return steamImagePath !== "" ? steamImagePath : Quickshell.iconPath("steam");
                }
                
                var entries = DesktopEntries.applications.values
                var appLower = appId.toLowerCase();
                if (appLower.indexOf("minecraft") >= 0) return Quickshell.iconPath("minecraft");

                for (var i = 0; i < entries.length; i++) {
                    var entryId = entries[i].id.toLowerCase();
                    if (entryId === appLower || entryId === appLower + ".desktop" || entryId.indexOf(appLower) >= 0)
                        return Quickshell.iconPath(entries[i].icon !== "" ? entries[i].icon : appId)
                }
                
                for (var j = 0; j < entries.length; j++) {
                    if (entries[j].name.toLowerCase() === appLower || entries[j].name.toLowerCase().indexOf(appLower) >= 0)
                        return Quickshell.iconPath(entries[j].icon !== "" ? entries[j].icon : appId)
                }
                
                if (modelData.title) {
                    var titleLower = modelData.title.toLowerCase();
                    
                    if (titleLower.indexOf("teams") >= 0) return Quickshell.iconPath("teams-for-linux");
                    if (titleLower.indexOf("minecraft") >= 0) return Quickshell.iconPath("minecraft");

                    for (var k = 0; k < entries.length; k++) {
                        var entryName = entries[k].name.toLowerCase();
                        if (titleLower.indexOf(entryName) >= 0 || entryName.indexOf(titleLower) >= 0) {
                            return Quickshell.iconPath(entries[k].icon !== "" ? entries[k].icon : appId);
                        }
                    }
                }
                return Quickshell.iconPath(appId)
            }

            source: resolvedIcon
            visible: appId !== ""
            z: isDragging ? 999 : 0
            
            Process {
                id: steamIconProc
                stdout: StdioCollector {
                    onStreamFinished: {
                        var output = text.trim(); 
                        windowIcon.steamImagePath = output;
                    }
                }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                property point pressPos: Qt.point(0, 0)
                property bool wasDragged: false
                property string cachedAddress: ""

                function updateCachedAddress() {
                    if (modelData && modelData.address !== undefined) {
                        cachedAddress = String(modelData.address);
                    }
                }

                Component.onCompleted: updateCachedAddress()
                Component.onDestruction: {
                    hoverPreviewTimer.stop();
                    if (cachedAddress !== "") {
                        root.dismissPreview(cachedAddress);
                    }
                }

                function buildWindowData() {
                    updateCachedAddress();
                    return {
                        address: cachedAddress,
                        title: (modelData && modelData.title) ? modelData.title : (windowIcon.appId || "Window"),
                        appId: windowIcon.appId,
                        icon: windowIcon.resolvedIcon,
                        toplevel: (modelData && modelData.wayland) ? modelData.wayland : null,
                        isFloating: (modelData && modelData.lastIpcObject && modelData.lastIpcObject.floating !== undefined) ? Boolean(modelData.lastIpcObject.floating) : false,
                        isPinned: (modelData && modelData.lastIpcObject && modelData.lastIpcObject.pinned !== undefined) ? Boolean(modelData.lastIpcObject.pinned) : false,
                        isFullscreen: (modelData && modelData.lastIpcObject && modelData.lastIpcObject.fullscreen !== undefined) ? (modelData.lastIpcObject.fullscreen > 0) : false,
                        workspace: (workspaceBtn && workspaceBtn.modelData) ? (workspaceBtn.isSpecial ? workspaceBtn.modelData.name : workspaceBtn.modelData.id) : "",
                        workspacesModule: root
                    };
                }

                function getAnchorPoint() {
                    return windowIcon.mapToItem(null, windowIcon.width / 2, windowIcon.height + 4);
                }

                Timer {
                    id: hoverPreviewTimer
                    interval: 500
                    repeat: false
                    onTriggered: {
                        if (dragArea.containsMouse && !windowIcon.isDragging && !SharedState.vramSavingMode && modelData) {
                            root.requestPreview(dragArea.buildWindowData(), dragArea.getAnchorPoint());
                        }
                    }
                }

                onContainsMouseChanged: {
                    if (containsMouse && !windowIcon.isDragging && !SharedState.vramSavingMode) {
                        updateCachedAddress();
                        hoverPreviewTimer.restart();
                    } else {
                        hoverPreviewTimer.stop();
                        if (cachedAddress !== "") {
                            root.dismissPreview(cachedAddress);
                        }
                    }
                }

                drag.target: windowIcon
                drag.axis: Drag.XAndYAxis
                drag.threshold: 4

                function handleDragStart() {
                    if (windowIcon.isDragging) return;
                    hoverPreviewTimer.stop();
                    if (cachedAddress !== "") {
                        root.dismissPreview(cachedAddress);
                    }
                    if (workspaceBtn) workspaceBtn.externalPressed = false;
                    dragArea.wasDragged = true;
                    windowIcon.isDragging = true;
                    if (workspaceBtn) workspaceBtn.activeDragCount++;
                    root.activeDragCount++;
                }

                function handleDragEnd() {
                    if (!windowIcon.isDragging && !dragArea.wasDragged) return;

                    var iconCenterInWindow = windowIcon.mapToItem(null, windowIcon.width / 2, windowIcon.height / 2);
                    var addr = String(modelData.address).trim();
                    if (addr.indexOf("0x") === 0) addr = addr.substring(2);
                    var winSelector = "address:0x" + addr;

                    // 1. Check if dropped on any workspace button (in activeWorkspaces or otherWorkspaces)
                    var targetBtn = root.findDropWorkspaceButton(iconCenterInWindow);
                    if (targetBtn) {
                        if (targetBtn === workspaceBtn) {
                            // Dropped on itself - do nothing
                        } else if (targetBtn.isEmptyWorkspace) {
                            var emptyMon = targetBtn.isOtherWorkspace && targetBtn.modelData && targetBtn.modelData.monitor 
                                           ? targetBtn.modelData.monitor.name : root.screenName;
                            if (emptyMon && emptyMon !== "") {
                                Hyprland.dispatch("hl.dsp.focus({ monitor = '" + emptyMon + "' })) and hl.dispatch(hl.dsp.window.move({ workspace = 'empty', window = '" + winSelector + "', follow = false })");
                            } else {
                                Hyprland.dispatch("hl.dsp.window.move({ workspace = 'empty', window = '" + winSelector + "', follow = false })");
                            }
                        } else if (targetBtn.modelData) {
                            var targetWsId = targetBtn.isSpecial ? targetBtn.modelData.name : targetBtn.modelData.id;
                            Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + targetWsId + "', window = '" + winSelector + "', follow = false })");
                        }
                    } else {
                        // 2. Check if dropped on the desktop (current monitor or other monitor)
                        var originMon = null;
                        var mons = Hyprland.monitors.values;
                        for (var i = 0; i < mons.length; i++) {
                            if (mons[i].name === root.screenName) {
                                originMon = mons[i];
                                break;
                            }
                        }
                        if (!originMon && Hyprland.focusedMonitor) {
                            originMon = Hyprland.focusedMonitor;
                        }

                        var globalX = originMon ? (originMon.x + iconCenterInWindow.x) : iconCenterInWindow.x;
                        var globalY = originMon ? (originMon.y + iconCenterInWindow.y) : iconCenterInWindow.y;

                        var targetMon = null;
                        for (var j = 0; j < mons.length; j++) {
                            var m = mons[j];
                            if (globalX >= m.x && globalX < m.x + m.width &&
                                globalY >= m.y && globalY < m.y + m.height) {
                                targetMon = m;
                                break;
                            }
                        }
                        if (!targetMon) targetMon = originMon;

                        var targetWs = targetMon && targetMon.activeWorkspace ? targetMon.activeWorkspace : null;
                        var isBelowBar = (iconCenterInWindow.y > Theme.moduleHeight + 5) || (targetMon !== originMon);
                        var isCurrentWs = (targetWs && workspaceBtn && workspaceBtn.modelData && 
                                           !workspaceBtn.isSpecial && workspaceBtn.modelData.id === targetWs.id);

                        if (isBelowBar && !isCurrentWs && targetWs) {
                            Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + targetWs.id + "', window = '" + winSelector + "', follow = false })");
                        }
                    }

                    windowIcon.isDragging = false;
                    windowIcon.x = 0;
                    windowIcon.y = 0;
                    if (workspaceBtn) workspaceBtn.activeDragCount = Math.max(0, workspaceBtn.activeDragCount - 1);
                    root.activeDragCount = Math.max(0, root.activeDragCount - 1);
                }

                property bool isDragActive: drag.active
                onIsDragActiveChanged: {
                    if (isDragActive && !windowIcon.isDragging) {
                        handleDragStart();
                    }
                }

                onPressed: (mouse) => {
                    dragArea.wasDragged = false;
                    dragArea.pressPos = Qt.point(mouse.x, mouse.y);
                    hoverPreviewTimer.stop();
                    if (mouse.button !== Qt.RightButton && cachedAddress !== "") {
                        root.dismissPreview(cachedAddress);
                    }
                    if (mouse.button === Qt.LeftButton && workspaceBtn) {
                        workspaceBtn.externalPressed = true;
                    }
                }

                onPositionChanged: (mouse) => {
                    if (!windowIcon.isDragging && (mouse.buttons & Qt.LeftButton)) {
                        var dx = mouse.x - dragArea.pressPos.x;
                        var dy = mouse.y - dragArea.pressPos.y;
                        if ((dx * dx + dy * dy) > 16) {
                            if (workspaceBtn) workspaceBtn.externalPressed = false;
                            handleDragStart();
                        }
                    }
                }

                onReleased: (mouse) => {
                    if (mouse.button === Qt.LeftButton && workspaceBtn) {
                        workspaceBtn.externalPressed = false;
                    }
                    if (windowIcon.isDragging || dragArea.wasDragged) {
                        handleDragEnd();
                    }
                }

                onCanceled: {
                    hoverPreviewTimer.stop();
                    if (cachedAddress !== "") {
                        root.dismissPreview(cachedAddress);
                    }
                    if (workspaceBtn) {
                        workspaceBtn.externalPressed = false;
                    }
                    if (windowIcon.isDragging || dragArea.wasDragged) {
                        handleDragEnd();
                    }
                }

                onClicked: (mouse) => {
                    if (dragArea.wasDragged) return;
                    hoverPreviewTimer.stop();
                    if (mouse.button === Qt.MiddleButton) {
                        var addr = String(modelData.address).trim();
                        if (addr.indexOf("0x") === 0) addr = addr.substring(2);
                        Hyprland.dispatch("hl.dsp.window.close({ window = 'address:0x" + addr + "' })");
                    } else if (mouse.button === Qt.LeftButton) {
                        if (workspaceBtn && workspaceBtn.modelData) {
                            if (workspaceBtn.isSpecial) {
                                var specName = workspaceBtn.modelData.name.replace(/^special:/, "");
                                root.toggleSpecial(specName);
                            } else {
                                Hyprland.dispatch("hl.dsp.focus({ workspace = '" + workspaceBtn.modelData.id + "' })");
                            }
                        }
                    } else if (mouse.button === Qt.RightButton) {
                        root.requestContextMenu(dragArea.buildWindowData(), dragArea.getAnchorPoint());
                    }
                }
            }
        }
    }
}
