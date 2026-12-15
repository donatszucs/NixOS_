import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.Pipewire

import "../elements"
import "../services"

ExpandableModule {
    id: audioModule

    readonly property var pwAudio: SystemServices.pwAudio
    readonly property bool isMuted: SystemServices.audioMuted
    readonly property real currentVolume: SystemServices.audioVolume

    pillPercent: bodyExpanded ? 0 : Math.round(currentVolume * 100)
    pillText: {
        var v = Math.round(currentVolume * 100)
        if (isMuted) return v + "% 󰖁"
        if (v === 0) return v + "% "
        if (v > 0 && v < 50) return v + "% "
        return v + "% "
    }
    pillVariant: bodyExpanded ? "neutral" : "dark"
    expandedPillLabel: "Audio"

    function getNode(nodeId) {
        return SystemServices.getAudioNode(nodeId)
    }

    readonly property var sinksModel: SystemServices.sinksModel
    readonly property var sourcesModel: SystemServices.sourcesModel

    cardWidth: 280
    dropdownAlignment: "center"

    onPillWheel: (wheel) => {
        if (pwAudio) {
            if (wheel.angleDelta.y > 0) {
                pwAudio.volume = Math.min(1.0, currentVolume + 0.02)
            } else {
                pwAudio.volume = Math.max(0.0, currentVolume - 0.02)
            }
            wheel.accepted = true
        }
    }

    dropdownComponent: Component {
        ColumnLayout {
            spacing: Theme.cardMargin

            BaseCard {
            id: sinkCard
                    Layout.fillWidth: true
                    implicitHeight: headerBar.height + sinkCol.implicitHeight + Theme.cardPadding * 2
                    headerTitle: "Output Devices"

                    headerControls: [
                        HeaderButton {
                            icon: ""
                            iconSize: 15
                            onClicked: testSoundProcess.running = true
                        },

                        HeaderButton {
                            icon: "󰓃"
                            iconSize: 15
                            onClicked: pavu.running = true
                        }
                    ]

                    ColumnLayout {
                        id: sinkCol
                        anchors {
                            top: sinkCard.headerBar.bottom
                            left: parent.left
                            right: parent.right
                            margins: Theme.cardPadding
                        }
                        spacing: 5

                        Repeater {
                            model: audioModule.sinksModel
                            delegate: ListButton {
                                id: sinkBtn
                                required property var modelData
                                required property int index

                                property var devNode: audioModule.getNode(modelData.id)
                                property var devAudio: devNode ? devNode.audio : null
                                property real devVolume: devAudio ? devAudio.volume : 0.0
                                property bool devMuted: devAudio ? devAudio.muted : false

                                readonly property bool isSinkActive: {
                                    var def = Pipewire.defaultAudioSink
                                    if (!def) return false
                                    if (def.id !== undefined && modelData.id !== undefined && def.id === modelData.id) return true
                                    if (def.name && devNode && devNode.name && def.name === devNode.name) return true
                                    return false
                                }

                                Layout.fillWidth: true
                                implicitHeight: 65
                                icon: modelData.icon
                                iconSize: Theme.fontSize + 3
                                variant: isSinkActive ? "blue" : "light"
                                active: isSinkActive
                                rightPadding: Theme.cardItemPadding

                                Process {
                                    id: actionProc
                                    command: ["bash", "-c", "wpctl set-default " + modelData.id]
                                }

                                onClicked: actionProc.running = true

                                content: ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.topMargin: 6
                                    Layout.bottomMargin: 6
                                    spacing: 6

                                    HoverMarqueeText {
                                        text: modelData.name
                                        textMaxWidth: audioModule.cardWidth - 92
                                        Layout.fillWidth: true
                                        fontFamily: Theme.font
                                        pixelSize: Theme.fontSize
                                        fontBold: isSinkActive
                                        textColor: sinkBtn.primaryTextColor
                                        forceHovered: sinkBtn.hovered
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        StyledSlider {
                                            id: devSlider
                                            Layout.fillWidth: true
                                            sliderHeight: 22
                                            radius: Theme.sliderRadius + 2
                                            from: 0.0
                                            to: 1.0
                                            value: devVolume
                                            showText: true
                                            text: devMuted ? "Muted" : Math.round(devVolume * 100) + "%"
                                            textColor: Theme.textPrimary
                                            onMoved: {
                                                if (devAudio) {
                                                    devAudio.volume = value
                                                    if (devAudio.muted && value > 0) {
                                                        devAudio.muted = false
                                                    }
                                                }
                                            }
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        ModuleButton {
                                            variant: devMuted ? "red" : (isSinkActive ? "light" : "neutral")
                                            label: devMuted ? "󰖁" : "󰕾"
                                            textFont: 15
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (devAudio) {
                                                    devAudio.muted = !devAudio.muted
                                                }
                                            }
                                            implicitHeight: 22
                                            implicitWidth: 22
                                            radius: Theme.sliderRadius + 2
                                            border.width: 2
                                            Layout.alignment: Qt.AlignVCenter
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                BaseCard {
                    id: sourceCard
                    Layout.fillWidth: true
                    implicitHeight: headerBar.height + sourceCol.implicitHeight + Theme.cardPadding * 2
                    headerTitle: "Input Devices"

                    headerControls: [
                        HeaderButton {
                            property var pwSourceAudio: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
                            property bool isMuted: pwSourceAudio ? pwSourceAudio.muted : false

                            icon: isMuted ? "" : ""
                            iconColor: isMuted ? Theme.statusRed : Theme.textPrimary
                            iconSize: 15
                            onClicked: {
                                if (pwSourceAudio) {
                                    pwSourceAudio.muted = !pwSourceAudio.muted
                                }
                            }
                        }
                    ]

                    ColumnLayout {
                        id: sourceCol
                        anchors {
                            top: sourceCard.headerBar.bottom
                            left: parent.left
                            right: parent.right
                            margins: Theme.cardPadding
                        }
                        spacing: 5

                        Repeater {
                            model: audioModule.sourcesModel
                            delegate: ListButton {
                                id: sourceBtn
                                required property var modelData
                                required property int index

                                readonly property bool isSourceActive: {
                                    var def = Pipewire.defaultAudioSource
                                    if (!def) return false
                                    if (def.id !== undefined && modelData.id !== undefined && def.id === modelData.id) return true
                                    return false
                                }

                                Layout.fillWidth: true
                                implicitHeight: 46
                                icon: modelData.icon
                                iconSize: Theme.fontSize + 3
                                variant: isSourceActive ? "blue" : "light"
                                active: isSourceActive

                                content: HoverMarqueeText {
                                    text: modelData.name
                                    textMaxWidth: audioModule.cardWidth - 92
                                    Layout.fillWidth: true
                                    fontFamily: Theme.font
                                    pixelSize: Theme.fontSize
                                    fontBold: isSourceActive
                                    textColor: sourceBtn.primaryTextColor
                                    forceHovered: sourceBtn.hovered
                                }

                                Process {
                                    id: actionSourceProc
                                    command: ["bash", "-c", "wpctl set-default " + modelData.id]
                                }

                                onClicked: actionSourceProc.running = true
                            }
                        }
                    }
                }
        }
    }

    Process {
        id: pavu
        command: ["bash", "-c", "pwvucontrol"]
    }

    Process {
        id: testSoundProcess
        command: ["bash", "-c", "REPO=$(dirname $(dirname $(realpath ~/.config/quickshell))); pw-play \"$REPO/misc/ping.ogg\""]
    }
}
