import QtQuick
import QtQuick.Layouts
import Quickshell.Io

import "../elements"
import "../services"

Rectangle {
    id: sysmonPanel

    property real targetWidth: 232
    property real cornerSize: Theme.inverseRadiusBase(targetWidth)
    property real cardBodyHeight: 296
    property real targetHeight: cardBodyHeight + Theme.cardMargin * 2 + cornerSize * 2
    property bool expanded: false
    property string screenName: ""
    property bool _viewerRegistered: false
    readonly property Item activeRegion: (expanded || implicitWidth > 0.5) ? containerRect : null

    color: "transparent"
    clip: true

    implicitWidth: expanded ? targetWidth : 0
    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint }
    }
    implicitHeight: targetHeight

    function _syncViewer() {
        if (expanded && !_viewerRegistered) {
            _viewerRegistered = true
            SysmonService.registerViewer()
        } else if (!expanded && _viewerRegistered) {
            _viewerRegistered = false
            SysmonService.unregisterViewer()
        }
    }

    onExpandedChanged: _syncViewer()
    Component.onDestruction: {
        if (_viewerRegistered) {
            _viewerRegistered = false
            SysmonService.unregisterViewer()
        }
    }

    IpcHandler {
        target: "sysmon-" + sysmonPanel.screenName
        function toggle(): void {
            if (sysmonPanel.expanded) {
                sysmonPanel.expanded = false;
            } else if (!SharedState.vramSavingMode) {
                sysmonPanel.expanded = true;
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        InverseRadius {
            cornerPosition: "bottomRight"
            sideAxis: "horizontal"
            sideLength: sysmonPanel.targetWidth
            sideMaxLength: sysmonPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: sysmonPanel.expanded
            expandingV: sysmonPanel.expanded
            animationDuration: Theme.horizontalDuration
        }

        Rectangle {
            id: containerRect
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, Theme.moduleOpacity)

            topLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            bottomLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topRightRadius: 0
            bottomRightRadius: 0

            clip: true
            visible: sysmonPanel.expanded || sysmonPanel.implicitWidth > 0.5

            Loader {
                id: contentLoader
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                    margins: Theme.cardMargin
                }
                width: sysmonPanel.targetWidth - Theme.cardMargin * 2
                active: sysmonPanel.expanded || sysmonPanel.implicitWidth > 0.5
                sourceComponent: sysmonCardComponent
            }
        }

        InverseRadius {
            cornerPosition: "topRight"
            sideAxis: "horizontal"
            sideLength: sysmonPanel.targetWidth
            sideMaxLength: sysmonPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: sysmonPanel.expanded
            expandingV: sysmonPanel.expanded
            animationDuration: Theme.horizontalDuration
        }
    }

    Component {
        id: sysmonCardComponent

        BaseCard {
            id: mainCard
            shadowEnabled: false
            anchors.fill: parent
            hasHeader: true
            headerIcon: "󱊖"
            headerTitle: "Monitor"

            headerControls: [
                HeaderButton {
                    icon: "󰅖"
                    iconSize: Theme.fontSize + 1
                    onClicked: sysmonPanel.expanded = false
                }
            ]

            ColumnLayout {
                anchors {
                    top: mainCard.headerBar.bottom
                    left: parent.left
                    right: parent.right
                    margins: Theme.cardPadding
                }
                spacing: 6

                Repeater {
                    model: 5
                    delegate: Rectangle {
                        id: tile
                        required property int index

                        readonly property string metricIcon: {
                            if (index === 0) return "";
                            if (index === 1) return "";
                            if (index === 2) return "󰢮";
                            if (index === 3) return "󰍛";
                            return "";
                        }
                        readonly property string metricLabel: {
                            if (index === 0) return "CPU";
                            if (index === 1) return "RAM";
                            if (index === 2) return "GPU";
                            if (index === 3) return "VRAM";
                            return SysmonService.powerLabel;
                        }
                        readonly property string metricBadge: {
                            if (index === 0) return SysmonService.hasCpuTemp ? SysmonService.cpuTempText : "";
                            if (index === 1) return Math.round(SysmonService.ramPercent) + "%";
                            if (index === 2) return SysmonService.hasGpuTemp ? SysmonService.gpuTempText : "";
                            if (index === 3) return Math.round(SysmonService.vramPercent) + "%";
                            return SysmonService.powerSubtext;
                        }
                        readonly property string metricValue: {
                            if (index === 0) return SysmonService.cpuUsage;
                            if (index === 1) return SysmonService.ramUsage;
                            if (index === 2) return SysmonService.gpuUsage;
                            if (index === 3) return SysmonService.vramUsage;
                            return SysmonService.powerValue;
                        }
                        readonly property real metricPercent: {
                            if (index === 0) return SysmonService.cpuPercent;
                            if (index === 1) return SysmonService.ramPercent;
                            if (index === 2) return SysmonService.gpuPercent;
                            if (index === 3) return SysmonService.vramPercent;
                            return SysmonService.powerPercent;
                        }
                        readonly property color baseAccent: {
                            if (index === 0) return Theme.statusBlue;
                            if (index === 2) return Theme.statusGreen;
                            if (index === 4) return Theme.statusYellow;
                            return Theme.palettePaper;
                        }
                        readonly property color accentColor: SysmonService.loadColor(metricPercent, baseAccent)
                        readonly property color badgeColor: {
                            if (index === 0 && SysmonService.hasCpuTemp) return SysmonService.tempColor(SysmonService.cpuTempC, Theme.textPrimary);
                            if (index === 2 && SysmonService.hasGpuTemp) return SysmonService.tempColor(SysmonService.gpuTempC, Theme.textPrimary);
                            return Theme.textPrimary;
                        }
                        readonly property real badgeOpacity: {
                            if ((index === 0 && SysmonService.hasCpuTemp && SysmonService.cpuTempC >= 72)
                                || (index === 2 && SysmonService.hasGpuTemp && SysmonService.gpuTempC >= 72)) {
                                return 0.95;
                            }
                            return 0.55;
                        }

                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: Theme.cardItemRadius
                        color: Theme.glassColor(accentColor, 0.08, 0.30)
                        border.width: 1
                        border.color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.22)

                        Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors {
                                fill: parent
                                leftMargin: 9
                                rightMargin: 9
                                topMargin: 6
                                bottomMargin: 7
                            }
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: tile.metricIcon
                                    color: tile.accentColor
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Text {
                                    text: tile.metricLabel
                                    color: Theme.textPrimary
                                    opacity: 0.72
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: true
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Text {
                                    visible: tile.metricBadge !== ""
                                    text: tile.metricBadge
                                    color: tile.badgeColor
                                    opacity: tile.badgeOpacity
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: tile.metricValue
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: true
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 4
                                radius: 2
                                color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.55)
                                clip: true

                                Rectangle {
                                    anchors {
                                        left: parent.left
                                        top: parent.top
                                        bottom: parent.bottom
                                    }
                                    width: parent.width * Math.max(0, Math.min(1, tile.metricPercent / 100))
                                    radius: 2
                                    color: tile.accentColor

                                    Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
