import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import "./modules"
import "./elements"
import "./services"
import "./apps"

Scope {
    id: screenScope

    required property var modelData

    readonly property color moduleShadowColor: Qt.rgba(0, 0, 0, 0.85)

    Component {
        id: panelShadowEffect
        MultiEffect {
            shadowEnabled: true
            shadowColor: screenScope.moduleShadowColor
            shadowBlur: 1.0
            shadowVerticalOffset: 4
            shadowHorizontalOffset: 0
        }
    }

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
                screenScope.closeAllOverlays()
            }
        }
    }

    Component.onCompleted: {
        SharedState.registerScreenPanels(screenScope.modelData.name, {
            launcher: launcherModule,
            cliphist: clipboardHistory,
            rbw: rbwMenu,
            sysmon: sysmonApp,
            savedmenu: savedMenu,
            notifications: notificationCenter
        })
    }

    Component.onDestruction: {
        SharedState.unregisterScreenPanels(screenScope.modelData.name)
    }

    HyprlandFocusGrab {
        windows: [topPanel, modalOverlayPanel, notifPanelWindow]
        active: !SharedState.vramSavingMode && (
            launcherModule.expanded
            || clipboardHistory.expanded
            || rbwMenu.expanded
            || notificationCenter.isManuallyOpen
            || notificationCenter.inlineReplyInputFocused
            || wallpaperPicker.expanded
            || windowContextMenu.isFullMenu
            || savedMenu.expanded
        )
        onCleared: {
            launcherModule.expanded = false
            wallpaperPicker.expanded = false
            clipboardHistory.closeMenu()
            rbwMenu.closeMenu()
            notificationCenter.isManuallyOpen = false
            notificationCenter.inlineReplyInputFocused = false
            windowContextMenu.close()
            savedMenu.closeMenu()
        }
    }

    PanelWindow {
        id: topPanel

        screen: screenScope.modelData
        visible: !SharedState.vramSavingMode
        color: "transparent"

        anchors {
            top: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: Math.round(Theme.moduleHeight)
        WlrLayershell.namespace: "quickshell"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        implicitHeight: screenScope.modelData.height

        Rectangle {
            id: topScreenDimmer
            anchors.fill: parent
            z: -2
            color: "black"
            property bool active: launcherModule.expanded
            opacity: active ? 0.2 : 0.0
            visible: opacity > 0.001
            Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: topBgMouseArea
            anchors.fill: parent
            z: -1
            enabled: launcherModule.expanded || windowContextMenu.isFullMenu
            visible: enabled
            onClicked: {
                launcherModule.expanded = false
                windowContextMenu.close()
            }
        }

        Item {
            id: dragRegionItem
            anchors.fill: parent
            visible: launcherModule.activeDragCount > 0
        }

        mask: Region {
            Region { item: topScreenDimmer.visible ? topScreenDimmer : null }
            Region { item: topBgMouseArea.enabled ? topBgMouseArea : null }
            Region { item: dragRegionItem.visible ? dragRegionItem : null }
            Region { item: leftSection.row }
            Region { item: launcherModule }
            Region { item: rightSection.row }
            Region { item: clockModule.activeRegion }
            Region { item: weatherModule.activeRegion }
            Region { item: nowPlayingModule.activeRegion }
            Region { item: lightSwitchModule.activeRegion }
            Region { item: audioModule.activeRegion }
            Region { item: connectionsModule.activeRegion }
            Region { item: trayModule.activeRegion }
            Region { item: systemModule.activeRegion }
            Region { item: windowContextMenu.isFullMenu ? windowContextMenu : null }
        }

        BackgroundEffect.blurRegion: Region {
            Region { item: topScreenDimmer.visible ? topScreenDimmer : null }
            Region { item: leftSection.row }
            Region { item: launcherModule }
            Region { item: rightSection.row }
            Region { item: clockModule.activeRegion }
            Region { item: weatherModule.activeRegion }
            Region { item: nowPlayingModule.activeRegion }
            Region { item: lightSwitchModule.activeRegion }
            Region { item: audioModule.activeRegion }
            Region { item: connectionsModule.activeRegion }
            Region { item: trayModule.activeRegion }
            Region { item: systemModule.activeRegion }
            Region { item: windowContextMenu.isOpen ? windowContextMenu.menuCard : null }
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
                implicitWidth: topPanel._leftSpacerWidth
                visible: implicitWidth > 0.1
                Behavior on implicitWidth {
                    NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint }
                }
                color: "transparent"
            }
            NowPlayingModule {
                Layout.alignment: Qt.AlignTop
                screenName: screenScope.modelData.name
                id: nowPlayingModule
            }
        }

        LauncherModule {
            id: launcherModule
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            screenName: screenScope.modelData.name

            onToggleWallpaperPicker: wallpaperPicker.expanded = !wallpaperPicker.expanded
            onToggleBitwardenMenu: {
                if (rbwMenu.expanded) {
                    rbwMenu.closeMenu()
                } else {
                    rbwMenu.openMenu()
                }
            }
            onToggleClipboardHistory: {
                if (clipboardHistory.expanded) {
                    clipboardHistory.closeMenu()
                } else {
                    clipboardHistory.openMenu()
                }
            }
            onRequestContextMenu: (winData, globalPos) => {
                windowContextMenu.open(winData, globalPos)
            }
            onRequestPreview: (winData, globalPos) => {
                windowContextMenu.openPreview(winData, globalPos)
            }
            onDismissPreview: (address) => {
                windowContextMenu.closePreview(address)
            }

            shadowColor: screenScope.moduleShadowColor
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
                screenName: screenScope.modelData.name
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

        WindowContextMenu {
            id: windowContextMenu
            workspacesModule: launcherModule.activeWorkspaces
            z: 9999
        }
    }

    PanelWindow {
        id: modalOverlayPanel

        screen: screenScope.modelData
        readonly property bool _wallpaperVisible: wallpaperPicker.expanded || wallpaperPicker.implicitWidth > 0.5
        readonly property bool _clipboardVisible: clipboardHistory.expanded || clipboardHistory.implicitWidth > 0.5
        readonly property bool _rbwVisible: rbwMenu.expanded || rbwMenu.implicitHeight > 0.5
        readonly property bool _savedVisible: savedMenu.expanded || savedMenu.implicitHeight > 0.5
        visible: !SharedState.vramSavingMode && (_wallpaperVisible || _clipboardVisible || _rbwVisible || _savedVisible || modalScreenDimmer.visible)
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: modalScreenDimmer
            anchors.fill: parent
            z: -2
            color: "black"
            property bool active: wallpaperPicker.expanded || clipboardHistory.expanded || rbwMenu.expanded || savedMenu.expanded
            opacity: active ? 0.2 : 0.0
            visible: opacity > 0.001
            Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: modalBgMouseArea
            anchors.fill: parent
            z: -1
            enabled: modalScreenDimmer.active
            visible: enabled
            onClicked: {
                wallpaperPicker.expanded = false
                clipboardHistory.closeMenu()
                rbwMenu.closeMenu()
                savedMenu.closeMenu()
            }
        }

        mask: Region {
            Region { item: modalScreenDimmer.visible ? modalScreenDimmer : null }
            Region { item: modalBgMouseArea.enabled ? modalBgMouseArea : null }
            Region { item: modalOverlayPanel._wallpaperVisible ? wallpaperPicker : null }
            Region { item: modalOverlayPanel._clipboardVisible ? clipboardHistory : null }
            Region { item: modalOverlayPanel._rbwVisible ? rbwMenu : null }
            Region { item: modalOverlayPanel._savedVisible ? savedMenu : null }
        }

        BackgroundEffect.blurRegion: Region {
            Region { item: modalScreenDimmer.visible ? modalScreenDimmer : null }
            Region { item: modalOverlayPanel._wallpaperVisible ? wallpaperPicker : null }
            Region { item: modalOverlayPanel._clipboardVisible ? clipboardHistory : null }
            Region { item: modalOverlayPanel._rbwVisible ? rbwMenu : null }
            Region { item: modalOverlayPanel._savedVisible ? savedMenu : null }
        }

        WallpaperPicker {
            id: wallpaperPicker
            anchors {
                verticalCenter: parent.verticalCenter
                right: parent.right
            }

            layer.enabled: modalOverlayPanel._wallpaperVisible
            layer.effect: panelShadowEffect
        }

        ClipboardHistory {
            id: clipboardHistory
            screenName: screenScope.modelData.name
            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
            }

            layer.enabled: modalOverlayPanel._clipboardVisible
            layer.effect: panelShadowEffect
        }

        RbwMenu {
            id: rbwMenu
            screenName: screenScope.modelData.name
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }

            layer.enabled: modalOverlayPanel._rbwVisible
            layer.effect: panelShadowEffect
        }

        SavedMenu {
            id: savedMenu
            screenName: screenScope.modelData.name
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }

            layer.enabled: modalOverlayPanel._savedVisible
            layer.effect: panelShadowEffect
        }
    }

    PanelWindow {
        id: sysmonPanelWindow

        screen: screenScope.modelData
        readonly property bool _sysmonVisible: sysmonApp.expanded || sysmonApp.implicitWidth > 0.5
        visible: !SharedState.vramSavingMode && _sysmonVisible
        color: "transparent"

        anchors {
            right: true
        }
        implicitWidth: Math.ceil(sysmonApp.targetWidth + 40)
        implicitHeight: Math.ceil(sysmonApp.targetHeight + 64)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {
            Region { item: sysmonApp.activeRegion }
        }

        BackgroundEffect.blurRegion: Region {
            Region { item: sysmonPanelWindow._sysmonVisible ? sysmonApp : null }
        }

        ResourceWatcherApp {
            id: sysmonApp
            screenName: screenScope.modelData.name
            anchors {
                verticalCenter: parent.verticalCenter
                right: parent.right
            }

            layer.enabled: sysmonPanelWindow._sysmonVisible
            layer.effect: panelShadowEffect
        }
    }

    PanelWindow {
        id: notifPanelWindow

        screen: screenScope.modelData
        visible: !SharedState.vramSavingMode
        color: "transparent"

        anchors {
            bottom: true
            right: true
        }
        readonly property bool _notifExpanded:
            notificationCenter.isCardOpen
            || notificationCenter.implicitWidth > Theme.moduleEdgeRadius + 1
            || notificationCenter.implicitHeight > Theme.moduleEdgeRadius + 1
        implicitWidth: Math.ceil(notificationCenter.cardWidth + 110)
        implicitHeight: Math.ceil(notificationCenter.maxCardHeight + 90)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        mask: Region {
            Region { item: notificationCenter }
        }

        BackgroundEffect.blurRegion: Region {
            Region { item: notifPanelWindow._notifExpanded ? notificationCenter : null }
        }

        NotificationCenter {
            id: notificationCenter
            screenName: screenScope.modelData.name
            anchors {
                bottom: parent.bottom
                right: parent.right
            }

            layer.enabled: notifPanelWindow._notifExpanded
            layer.effect: panelShadowEffect
        }
    }

    PanelWindow {
        id: bottomLeftCornerWindow

        screen: screenScope.modelData
        visible: !SharedState.vramSavingMode
        color: "transparent"

        anchors {
            bottom: true
            left: true
        }
        implicitWidth: Theme.moduleEdgeRadius
        implicitHeight: Theme.moduleEdgeRadius
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "qs-corner"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        InverseRadius {
            id: bottomLeftBorder
            cornerPosition: "bottomLeft"
            color: Theme.palette("dark").base
            anchors {
                bottom: parent.bottom
                left: parent.left
            }
        }
    }
}
