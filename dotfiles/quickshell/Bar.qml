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

    // Full-screen surface lets dropdowns render below the bar.
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Spacer window below reserves barHeight.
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
        Region {
            item: leftSection.row
        }

        Region {
            item: launcherModule
        }

        Region {
            item: rightSection.row
        }

        Region { item: clockModule.activeRegion }
        Region { item: weatherModule.activeRegion }
        Region { item: nowPlayingModule.activeRegion }
        Region { item: lightSwitchModule.activeRegion }
        Region { item: audioModule.activeRegion }
        Region { item: connectionsModule.activeRegion }
        Region { item: trayModule.activeRegion }
        Region { item: systemModule.activeRegion }

        Region {
            item: sysmonApp.activeRegion
        }

        Region {
            item: wallpaperPicker
        }

        Region {
            item: clipboardHistory
        }
        Region {
            item: rbwMenu
        }

        Region {
            item: notificationCenter
        }

        // Capture input only in full right-click mode.
        Region {
            item: windowContextMenu.isFullMenu ? windowContextMenu : null
        }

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


    // Reserve bar width so expanded dropdowns and side fillets stay inside leftSection.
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

    BarSection {
        id: rightSection
        edge: "right"
        shadowEffect: panelShadowEffect

        LightSwitchModule {
            Layout.alignment: Qt.AlignTop
            id: lightSwitchModule
        }
        VirtualKeyboardModule {
            Layout.alignment: Qt.AlignTop
            id: virtualKeyboardModule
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


    InverseRadius {
        id: bottomLeftBorder
        cornerPosition: "bottomLeft"
        color: Theme.palette("dark").base
        anchors {
            bottom: parent.bottom
            left: parent.left
        }
    }

    // Reserve barHeight for tiled and maximized windows.
    PanelWindow {
        screen: topPanel.modelData
        visible: !SharedState.vramSavingMode
        anchors { top: true; left: true; right: true }
        implicitHeight: Theme.moduleHeight
        color: "transparent"
        mask: Region {}
    }
    
}
