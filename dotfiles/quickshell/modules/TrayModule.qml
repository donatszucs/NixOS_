import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

import "../elements"

ExpandableModule {
    id: root

    useDefaultPill: false
    property int openMenus: 0
    collapseOnHoverExit: openMenus === 0
    onRawHoveredChanged: if (rawHovered && !expanded) expanded = true

    // This MUST be assigned when you create the component in your main file
    property var parentWindow: null
    shrinkEnabled: false
    
    collapsedWidth: topRow.implicitWidth
    
    expandedHeight: trayCard.implicitHeight + Theme.moduleHeight + Theme.pillExpandedMargin * 2

    // Overlay dropdown setup
    expandedDropdownWidth: Math.max(topRow.implicitWidth, trayCard.implicitWidth + Theme.pillExpandedMargin * 2)
    dropdownAlignment: "center"

    expandedBottomLeftRadius: expandedDropdownWidth / 2
    expandedBottomRightRadius: expandedDropdownWidth / 2

    leftCornerStyle: "side"
    rightCornerStyle: "side"

    Process {
        id: missioncenterProcess
        command: ["bash", "-c", "missioncenter"]
    }

    RowLayout {
        id: topRow
        z: 10
        spacing: 0
        layoutDirection: Qt.RightToLeft
        anchors {
            right: parent.right
            top: parent.top
        }

        HeaderButton {
            id: notificationButton
            z: 1
            icon: "󱊖"
            implicitWidth: Theme.moduleHeight + 6
            implicitHeight: Theme.moduleHeight
            textFont: Theme.fontSize + 1

            bottomRightRadius: (root.expanded || root.pillDropped) ? Theme.moduleEdgeRadius : 0
            bottomLeftRadius: (root.expanded || root.pillDropped) ? Theme.moduleEdgeRadius : 0

            onClicked: missioncenterProcess.running = true
        }
    }

    // Tray items — revealed in the overlay below the header
    BaseCard {
        id: trayCard
        parent: root.overlay
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.pillExpandedMargin
        
        color: Theme.divider
        radius: implicitWidth / 2

        implicitWidth: trayColumn.implicitWidth + 12
        implicitHeight: trayColumn.implicitHeight + 12

        // Visible when expanded or animating close (clipped)
        visible: root.contentVisible && trayColumn.implicitHeight > 0
        opacity: root.contentOpacity

        ColumnLayout {
            id: trayColumn
            anchors.centerIn: parent
            spacing: 5

            Repeater {
                model: SystemTray.items

                delegate: HeaderButton {
                    id: trayItemDelegate
                    required property var modelData
                    property bool menuOpen: false

                    onMenuOpenChanged: {
                        if (menuOpen) root.openMenus++
                        else root.openMenus--
                    }
                    Component.onDestruction: {
                        if (menuOpen) root.openMenus--
                    }

                    implicitWidth: Theme.moduleHeight * 0.7
                    implicitHeight: Theme.moduleHeight * 0.7

                    Image {
                        anchors.centerIn: parent
                        opacity: !trayItemDelegate.enabled ? trayItemDelegate.disabledOpacity : (trayItemDelegate.pressed ? trayItemDelegate.pressedOpacity : (trayItemDelegate.hovered ? trayItemDelegate.hoverOpacity : trayItemDelegate.normalOpacity))
                        scale: trayItemDelegate.pressed ? 0.90 : (trayItemDelegate.hovered ? 1.2 : 1.0)
                        Behavior on opacity { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic } }
                        source: {
                            var s = String(modelData.icon)
                            var idx = s.indexOf("?path=")
                            if (idx !== -1) {
                                var nameOnly = s.substring(0, idx).split("/").pop()
                                var dir = s.substring(idx + 6)
                                return "file://" + dir + "/" + nameOnly + ".png"
                            }
                            return modelData.icon
                        }
                        width: Theme.moduleHeight - 18
                        height: Theme.moduleHeight - 18
                        sourceSize.width: 25
                        sourceSize.height: 25
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    // 1. Define the Menu Anchor
                    QsMenuAnchor {
                        id: menuAnchor
                        menu: modelData.menu
                        
                        // Use explicit parentWindow if provided, otherwise resolve from Window attached property
                        anchor.window: root.parentWindow ?? root.Window.window 
                        
                        // Width and height can be bound directly
                        anchor.rect.width: trayItemDelegate.width
                        anchor.rect.height: trayItemDelegate.height

                        onOpened: trayItemDelegate.menuOpen = true
                        onClosed: trayItemDelegate.menuOpen = false
                    }

                    Connections {
                        target: SharedState
                        function onVramSavingModeChanged() {
                            if (SharedState.vramSavingMode && menuAnchor.visible) {
                                menuAnchor.close()
                            }
                        }
                    }

                    // 2. Trigger the anchor to open
                    hovered: trayMouse.containsMouse

                    MouseArea {
                        id: trayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressed: trayItemDelegate.pressed = true
                        onReleased: trayItemDelegate.pressed = false
                        onCanceled: trayItemDelegate.pressed = false
                        
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                var win = root.parentWindow ?? root.Window.window
                                if (modelData.hasMenu && win !== null) {
                                    // Map the icon's local coordinates to the main scene (window)
                                    let mapped = trayItemDelegate.mapToItem(null, 0, 30)
                                    menuAnchor.anchor.rect.x = mapped.x
                                    menuAnchor.anchor.rect.y = mapped.y
                                    
                                    menuAnchor.open()
                                }
                            } else {
                                modelData.activate()
                            }
                        }
                    }
                }
            }
        }
    }
}
