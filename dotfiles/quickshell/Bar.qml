import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import "./modules"
import "./elements"
import "./apps"

PanelWindow {
    id: topPanel

    required property var modelData
    screen: modelData
    visible: !SharedState.vramSavingMode

    property color moduleShadowColor: Qt.rgba(0, 0, 0, 0.85)

    Component {
        id: panelShadowEffect
        MultiEffect {
            shadowEnabled: true
            shadowColor: topPanel.moduleShadowColor
            shadowBlur: 1.0
            shadowVerticalOffset: 4
            shadowHorizontalOffset: 0
        }
    }

    color: "transparent"

    // Cover the full screen so children can render below the bar strip
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // No space reservation here — handled by the spacer window below
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function closeAllOverlays() {
        var expandable = [
            launcherModule, wallpaperPicker, sysmonApp,
            clockModule, weatherModule, nowPlayingModule,
            lightSwitchModule, audioModule, connectionsModule,
            trayModule, systemModule
        ]
        for (var i = 0; i < expandable.length; ++i) {
            expandable[i].expanded = false
        }
        clipboardHistory.closeMenu()
        rbwMenu.closeMenu()
        notificationCenter.isManuallyOpen = false
        notificationCenter.inlineReplyInputFocused = false
        windowContextMenu.close()
        savedMenu.closeMenu()
    }

    Connections {
        target: SharedState
        function onVramSavingModeChanged() {
            if (SharedState.vramSavingMode) {
                topPanel.closeAllOverlays()
            }
        }
    }

    HyprlandFocusGrab {
        windows: [topPanel]
        active: !SharedState.vramSavingMode && (launcherModule.expanded || clipboardHistory.expanded || rbwMenu.expanded || notificationCenter.inlineReplyInputFocused || wallpaperPicker.expanded || windowContextMenu.isFullMenu || savedMenu.expanded)
        onCleared: {
            launcherModule.expanded = false
            wallpaperPicker.expanded = false
            clipboardHistory.closeMenu()
            rbwMenu.closeMenu()
            notificationCenter.inlineReplyInputFocused = false
            windowContextMenu.close()
            savedMenu.closeMenu()
        }
    }

    Rectangle {
        id: screenDimmer
        anchors.fill: parent
        z: -2
        color: "black"
        property bool active: launcherModule.expanded || clipboardHistory.expanded || rbwMenu.expanded || wallpaperPicker.expanded || savedMenu.expanded
        opacity: active ? 0.2 : 0.0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
    }

    mask: Region {
        
        Region {
            item: screenDimmer.visible ? screenDimmer : null
        }
        Region {
            item: bgMouseArea.enabled ? bgMouseArea : null
        }
        Region {
            item: dragRegionItem.visible ? dragRegionItem : null
        }
        // Left modules interaction region
        Region {
            item: leftSection.row
        }

        Region {
            item: launcherModule
        }

        // Right modules interaction region
        Region {
            item: rightSection.row
        }

        // Expandable module interaction regions
        Region { item: clockModule.activeRegion }
        Region { item: weatherModule.activeRegion }
        Region { item: nowPlayingModule.activeRegion }
        Region { item: lightSwitchModule.activeRegion }
        Region { item: audioModule.activeRegion }
        Region { item: connectionsModule.activeRegion }
        Region { item: trayModule.activeRegion }
        Region { item: systemModule.activeRegion }

        // Resource Watcher interaction region (right edge)
        Region {
            item: sysmonApp.activeRegion
        }

        // Wallpaper Picker interaction region (side edge)
        Region {
            item: wallpaperPicker
        }

        // Clipboard History interaction region (left edge)
        Region {
            item: clipboardHistory
        }
        // RbwMenu expanded region (drops below bar from center)
        Region {
            item: rbwMenu
        }

        // Notification Center region (bottom-right)
        Region {
            item: notificationCenter
        }

        // Window Context Menu region (only capture input in full right-click mode)
        Region {
            item: windowContextMenu.isFullMenu ? windowContextMenu : null
        }

        // Saved Menu region (bottom-center)
        Region {
            item: savedMenu
        }

    }

    BackgroundEffect.blurRegion: Region {
        Region { item: screenDimmer.visible ? screenDimmer : null }
        Region { item: leftSection.row }
        Region { item: launcherModule }
        Region { item: rightSection.row }
        Region { item: wallpaperPicker }
        Region { item: clipboardHistory }
        Region { item: rbwMenu }
        Region { item: savedMenu }
        Region { item: notificationCenter }
        Region { item: sysmonApp }

        // Expandable module flowing backgrounds
        Region { item: clockModule.activeRegion }
        Region { item: weatherModule.activeRegion }
        Region { item: nowPlayingModule.activeRegion }
        Region { item: lightSwitchModule.activeRegion }
        Region { item: audioModule.activeRegion }
        Region { item: connectionsModule.activeRegion }
        Region { item: trayModule.activeRegion }
        Region { item: systemModule.activeRegion }
        Region { item: bottomLeftBorder }
        Region { item: windowContextMenu.isOpen ? windowContextMenu.menuCard : null }
    }

    // Background MouseArea to close the launcher when clicking outside of it
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        visible: enabled
        enabled: launcherModule.expanded || clipboardHistory.expanded || rbwMenu.expanded || wallpaperPicker.expanded || notificationCenter.isManuallyOpen || windowContextMenu.isFullMenu || savedMenu.expanded
        onClicked: {
            launcherModule.expanded = false
            wallpaperPicker.expanded = false
            clipboardHistory.closeMenu()
            rbwMenu.closeMenu()
            notificationCenter.isManuallyOpen = false
            windowContextMenu.close()
            savedMenu.closeMenu()
        }
        z: -1
    }

    Item {
        id: dragRegionItem
        anchors.fill: parent
        visible: launcherModule.activeDragCount > 0
    }


    // Left-row spacer — reserves enough bar width so expanded dropdowns
    // and their proportional side inverse radii stay flush inside leftSection's flat bottom edge.
    readonly property real _leftSpacerWidth: {
        var edgeR = Theme.moduleEdgeRadius
        if (clockModule.bodyExpanded) {
            var reqC = clockModule.expandedDropdownWidth + clockModule.expandedSideRadiusH + nowPlayingModule.collapsedBottomRightRadius
            return Math.max(0, reqC - (100 + weatherModule.collapsedWidth + nowPlayingModule.collapsedWidth))
        }
        if (weatherModule.bodyExpanded) {
            var leftX = Math.max(edgeR + weatherModule.expandedSideRadiusH, clockModule.collapsedWidth + (100 - weatherModule.expandedDropdownWidth) / 2)
            var reqW = leftX + weatherModule.expandedDropdownWidth + weatherModule.expandedSideRadiusH + nowPlayingModule.collapsedBottomRightRadius
            return Math.max(0, reqW - (clockModule.collapsedWidth + 100 + nowPlayingModule.collapsedWidth))
        }
        if (nowPlayingModule.bodyExpanded) {
            var reqN = nowPlayingModule.expandedDropdownWidth + nowPlayingModule.expandedSideRadiusH + edgeR
            return Math.max(0, reqN - (clockModule.collapsedWidth + weatherModule.collapsedWidth + 100))
        }
        return 0
    }
    // ── LEFT ─────────────────────────────────────────────────────────────
    BarSection {
        id: leftSection
        edge: "left"
        shadowEffect: panelShadowEffect

        ClockModule {
            Layout.alignment: Qt.AlignTop
            id: clockModule
        }
        WeatherModule {
            Layout.alignment: Qt.AlignTop
            id: weatherModule
        }
        // Spacer: grows when an expanded dropdown would overflow NowPlaying's right edge
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitHeight: Theme.moduleHeight
            implicitWidth: _leftSpacerWidth
            visible: implicitWidth > 0.1
            Behavior on implicitWidth {
                NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint }
            }
            color: "transparent"
        }
        NowPlayingModule {
            Layout.alignment: Qt.AlignTop
            id: nowPlayingModule
        }
    }

    // ── CENTER ───────────────────────────────────────────────────────────

    LauncherModule {
        id: launcherModule
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        screenName: modelData.name

        onToggleWallpaperPicker: wallpaperPicker.expanded = !wallpaperPicker.expanded
        onToggleBitwardenMenu: {
            if (rbwMenu.expanded) {
                rbwMenu.closeMenu();
            } else {
                rbwMenu.openMenu();
            }
        }
        onToggleClipboardHistory: {
            if (clipboardHistory.expanded) {
                clipboardHistory.closeMenu();
            } else {
                clipboardHistory.openMenu();
            }
        }
        onRequestContextMenu: (winData, globalPos) => {
            windowContextMenu.open(winData, globalPos);
        }
        onRequestPreview: (winData, globalPos) => {
            windowContextMenu.openPreview(winData, globalPos);
        }
        onDismissPreview: (address) => {
            windowContextMenu.closePreview(address);
        }

        shadowColor: topPanel.moduleShadowColor
    }

    // ── RIGHT ────────────────────────────────────────────────────────────
    BarSection {
        id: rightSection
        edge: "right"
        shadowEffect: panelShadowEffect

        LightSwitchModule {
            Layout.alignment: Qt.AlignTop
            id: lightSwitchModule
        }
        MonitorBrightnessModule {
            Layout.alignment: Qt.AlignTop
            screenName: modelData.name
            id: monitorBrightnessModule
        }
        AudioModule {
            Layout.alignment: Qt.AlignTop
            id: audioModule
        }
        ConnectionsModule {
            Layout.alignment: Qt.AlignTop
            id: connectionsModule
        }
        VirtualKeyboardModule {
            Layout.alignment: Qt.AlignTop
            id: virtualKeyboardModule
        }
        TrayModule {
            Layout.alignment: Qt.AlignTop
            id: trayModule
            parentWindow: topPanel
        }
        SystemModule {
            Layout.alignment: Qt.AlignTop
            id: systemModule
        }
    }

    // ── OTHER MODULES ────────────────────────────────────────────────────────────

    ResourceWatcherApp {
        id: sysmonApp
        screenName: modelData.name
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    WallpaperPicker {
        id: wallpaperPicker
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    ClipboardHistory {
        id: clipboardHistory
        screenName: modelData.name
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    RbwMenu {
        id: rbwMenu
        screenName: modelData.name
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    NotificationCenter {
        id: notificationCenter 
        screenName: modelData.name

        anchors {
            bottom: parent.bottom
            right: parent.right
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    SavedMenu {
        id: savedMenu
        screenName: modelData.name
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        layer.enabled: true
        layer.effect: panelShadowEffect
    }

    WindowContextMenu {
        id: windowContextMenu
        workspacesModule: launcherModule.activeWorkspaces
        z: 9999
    }


    // Borders

    InverseRadius {
        id: bottomLeftBorder
        cornerPosition: "bottomLeft"
        color: Theme.palette("dark").base
        anchors {
            bottom: parent.bottom
            left: parent.left
        }
    }

    // Invisible spacer window — its sole job is to reserve barHeight so that
    // tiled/maximised windows start below the bar
    PanelWindow {
        screen: topPanel.modelData
        visible: !SharedState.vramSavingMode
        anchors { top: true; left: true; right: true }
        implicitHeight: Theme.moduleHeight
        color: "transparent"
        mask: Region {}
    }
    
}
