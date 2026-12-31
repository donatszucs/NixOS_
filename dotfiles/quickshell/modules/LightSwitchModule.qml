import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects

import "../elements"
import "../services"

ExpandableModule {
    id: root
    cardWidth: 240

    pillPercent: bodyExpanded ? 0 : (SharedState.lightAvailable && SharedState.lightActive ? SharedState.lightBrightness : 0)
    pillText: {
        if (!SharedState.lightAvailable) return "Offline"
        if (SharedState.lightActive) return SharedState.lightBrightness + "% 󱩒"
        return "Off 󱩎"
    }
    pillVariant: bodyExpanded ? "neutral" : SharedState.lightVariant
    expandedPillLabel: "Lights"

    collapsedBottomLeftRadius:  Theme.moduleEdgeRadius
    collapsedBottomRightRadius: 0

    leftCornerStyle: "top"
    rightCornerStyle: "side"
    dropdownAlignment: "left"

    onPillRightClicked: {
        SharedState.toggleLight()
    }

    onPillWheel: (wheel) => {
        if (wheel.angleDelta.y > 0) {
            SharedState.adjustLightBrightness(5)
        } else if (wheel.angleDelta.y < 0) {
            SharedState.adjustLightBrightness(-5)
        }
        wheel.accepted = true
    }

    dropdownComponent: Component {
        ColumnLayout {
            spacing: Theme.cardMargin

            BaseCard {
                id: whiteCard
                Layout.fillWidth: true
                implicitHeight: headerBar.height + whiteContent.implicitHeight + Theme.cardPadding * 2
                headerTitle: "White"

                headerControls: [
                    HeaderButton {
                        id: resetButton
                        icon: "󰜉"
                        iconSize: Theme.fontSize + 2
                        onClicked: {
                            colorDebounceTimer.stop()
                            SharedState.setLightWhite()
                        }
                    },

                    ModuleButton {
                        id: lightSwitchButton
                        variant: SharedState.lightActive ? "light" : "neutral"
                        label: !SharedState.lightAvailable ? "Offline" : (SharedState.lightActive ? "On 󱩒" : "Off 󱩎")
                        textFont: Theme.fontSize - 3
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SharedState.toggleLight()
                        implicitHeight: 26
                        radius: Theme.cardButtonRadius
                        border.width: 2
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: 2

                        Behavior on implicitWidth {
                            NumberAnimation { duration: Theme.horizontalDuration / 2 }
                        }
                    }
                ]

                ColumnLayout {
                    id: whiteContent
                    anchors {
                        top: whiteCard.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: Theme.cardPadding
                    }
                    spacing: 10

                    StyledSlider {
                        id: brightSlider
                        Layout.fillWidth: true
                        sliderHeight: 28
                        radius: Theme.cardItemRadius
                        from: 1
                        to: 100
                        scrollStep: 5
                        showText: true
                        text: "󰃠 " + SharedState.lightBrightness + "%"
                        onMoved: SharedState.setLightBrightness(Math.round(value))
                        Layout.alignment: Qt.AlignVCenter

                        Binding {
                            target: brightSlider
                            property: "value"
                            value: SharedState.lightBrightness
                            when: !brightSlider.pressed
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Slider {
                            id: tempSlider
                            Layout.fillWidth: true
                            implicitHeight: 28
                            padding: 0
                            from: 2500
                            to: 6500
                            stepSize: 50

                            Binding {
                                target: tempSlider
                                property: "value"
                                value: SharedState.lightColorTemp
                                when: !tempSlider.pressed
                            }

                            HoverHandler {
                                cursorShape: Qt.PointingHandCursor
                            }

                            WheelHandler {
                                target: tempSlider
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: (event) => {
                                    if (event.angleDelta.y === 0) return
                                    var dir = event.angleDelta.y > 0 ? 1 : -1
                                    var next = Math.max(2500, Math.min(6500, SharedState.lightColorTemp + dir * 200))
                                    colorDebounceTimer.stop()
                                    SharedState.setLightColorTemp(next)
                                    event.accepted = true
                                }
                            }

                            onMoved: {
                                colorDebounceTimer.stop()
                                SharedState.setLightColorTemp(Math.round(value))
                            }

                            onPressedChanged: {
                                // Apply temp mode even when clicking at the slider's current Kelvin value.
                                if (!pressed && SharedState.lightIsColorMode) {
                                    colorDebounceTimer.stop()
                                    SharedState.setLightColorTemp(Math.round(value))
                                }
                            }

                            background: Rectangle {
                                implicitHeight: 28
                                radius: Theme.cardItemRadius
                                border.width: 2
                                border.color: Theme.palette("neutral").border
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#ff9e3d" }
                                    GradientStop { position: 0.375; color: "#fff4e0" }
                                    GradientStop { position: 0.65; color: "#f5f8ff" }
                                    GradientStop { position: 1.0; color: "#b8dcff" }
                                }

                                Rectangle {
                                    width: 10
                                    height: parent.height - 6
                                    radius: 5
                                    y: 3
                                    x: 3 + tempSlider.visualPosition * (parent.width - width - 6)
                                    color: "white"
                                    border.width: 2
                                    border.color: Theme.paletteInk
                                    opacity: SharedState.lightIsColorMode ? 0.45 : 1.0

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.horizontalDuration }
                                    }
                                }
                            }

                            handle: Rectangle {
                                color: "transparent"
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            Layout.topMargin: 2

                            Text {
                                text: "Warm"
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 4
                                color: Theme.textPrimary
                                opacity: 0.65
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: SharedState.lightColorTemp + "K"
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                                font.bold: true
                                color: Theme.textPrimary
                                opacity: SharedState.lightIsColorMode ? 0.45 : 0.95
                            }

                            Text {
                                text: "Cool"
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 4
                                color: Theme.textPrimary
                                opacity: 0.65
                            }
                        }
                    }
                }
            }

            BaseCard {
                id: colorCard
                Layout.fillWidth: true
                implicitHeight: headerBar.height + 115
                headerTitle: "Color"

                headerControls: [
                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: 6
                        color: SharedState.lightIsColorMode
                            ? Qt.hsva(SharedState.lightHue / 360.0, SharedState.lightSaturation / 100.0, 1.0, 1.0)
                            : "transparent"
                        border.width: 2
                        border.color: SharedState.lightIsColorMode
                            ? Theme.paletteInk
                            : Theme.palette("neutral").border
                    }
                ]

                Item {
                    id: colorPickerArea
                    z: 10
                    clip: true
                    anchors {
                        top: colorCard.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    // Soft SDF alpha mask matching NowPlayingModule thumbnail fade.
                    Item {
                        id: colorPickerMask
                        anchors.fill: colorPickerGradient
                        visible: false
                        layer.enabled: width > 0 && height > 0
                        layer.smooth: true

                        RectangularShadow {
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: Theme.cardRadius - 3
                            blur: 13
                            spread: 0
                            color: "white"
                        }
                    }

                    Item {
                        id: colorPickerGradient
                        anchors.fill: parent
                        opacity: 1.0
                        layer.enabled: width > 0 && height > 0
                        layer.smooth: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: colorPickerMask
                            maskThresholdMin: 0.60
                            maskSpreadAtMin: 0.99
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0 / 6.0; color: "#ff0000" }
                                GradientStop { position: 1.0 / 6.0; color: "#ffff00" }
                                GradientStop { position: 2.0 / 6.0; color: "#00ff00" }
                                GradientStop { position: 3.0 / 6.0; color: "#00ffff" }
                                GradientStop { position: 4.0 / 6.0; color: "#0000ff" }
                                GradientStop { position: 5.0 / 6.0; color: "#ff00ff" }
                                GradientStop { position: 6.0 / 6.0; color: "#ff0000" }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: "#ffffff" }
                            }
                        }
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        x: Math.max(5, Math.min(colorPickerArea.width - width - 5, (SharedState.lightHue / 360.0) * colorPickerArea.width - width / 2))
                        y: Math.max(5, Math.min(colorPickerArea.height - height - 5, (1.0 - SharedState.lightSaturation / 100.0) * colorPickerArea.height - height / 2))
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.paletteInk
                        opacity: SharedState.lightIsColorMode ? 1.0 : 0.45

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.horizontalDuration }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 10
                            height: 10
                            radius: 5
                            color: Qt.hsva(SharedState.lightHue, SharedState.lightSaturation)
                            border.width: 2
                            border.color: "white"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        propagateComposedEvents: false

                        function pickAt(mx, my) {
                            var nx = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                            var ny = Math.max(0, Math.min(1, my / Math.max(1, height)))
                            SharedState.lightHue = Math.round(nx * 360)
                            SharedState.lightSaturation = Math.round((1.0 - ny) * 100)
                            SharedState.lightIsColorMode = SharedState.lightSaturation > 0
                            colorDebounceTimer.restart()
                        }

                        onPressed: mouse => pickAt(mouse.x, mouse.y)
                        onPositionChanged: mouse => { if (pressed) pickAt(mouse.x, mouse.y) }
                    }
                }
            }
        }
    }

    Timer {
        id: colorDebounceTimer
        interval: 100
        repeat: false
        onTriggered: SharedState.setLightColor(SharedState.lightHue, SharedState.lightSaturation)
    }

    Component.onCompleted: SharedState.updateLightState()
}
