import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

import "../elements"

Rectangle {
    id: wallpaperPanel

    property real targetWidth: 520
    property real targetHeight: 800
    property bool expanded: false
    property var wallpapers: []
    property var _pendingWallpapers: []
    property int lastRealIndex: 0

    color: "transparent"
    clip: true

    implicitWidth: expanded ? targetWidth : 0
    Behavior on implicitWidth { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint } }

    implicitHeight: targetHeight

    onExpandedChanged: {
        if (expanded) {
            wallpaperPanel._pendingWallpapers = [];
            thumbSyncProc.running = false;
            thumbSyncProc.running = true;
        }
    }

    Process {
        id: thumbSyncProc
        command: [
            "bash",
            Quickshell.env("HOME") + "/.config/quickshell/scripts/WallpaperSetup/cache-wallpaper.sh",
            "thumbs-all",
            Quickshell.env("HOME") + "/Pictures/wallpapers"
        ]
        stdout: SplitParser {
            onRead: line => {
                var t = line.trim();
                if (t === "") return;
                var parts = t.split("\t");
                if (parts.length < 3) return;
                wallpaperPanel._pendingWallpapers.push({
                    fileName: parts[0],
                    filePath: parts[1],
                    thumbPath: parts[2]
                });
            }
        }
        onExited: (code, status) => {
            wallpaperPanel.wallpapers = wallpaperPanel._pendingWallpapers.slice();
            wallpaperPanel._pendingWallpapers = [];
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        InverseRadius {
            cornerPosition: "bottomRight"
            sideAxis: "horizontal"
            sideLength: wallpaperPanel.targetWidth
            sideMaxLength: wallpaperPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: wallpaperPanel.expanded
            expandingV: wallpaperPanel.expanded
        }

        Rectangle {
            id: containerRect

            width: wallpaperPanel.implicitWidth
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Qt.rgba(Theme.dark.base.r, Theme.dark.base.g, Theme.dark.base.b, Theme.moduleOpacity)

            topLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            bottomLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topRightRadius: 0
            bottomRightRadius: 0

            clip: true
            visible: wallpaperPanel.expanded || wallpaperPanel.implicitWidth > 0.5

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: wallpaperPanel.expanded || wallpaperPanel.implicitWidth > 0.5
                sourceComponent: wallpaperCardComponent
                onActiveChanged: {
                    if (!active) {
                        wallpaperPanel.wallpapers = [];
                    }
                }
            }
        }

        InverseRadius {
            cornerPosition: "topRight"
            sideAxis: "horizontal"
            sideLength: wallpaperPanel.targetWidth
            sideMaxLength: wallpaperPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: wallpaperPanel.expanded
            expandingV: wallpaperPanel.expanded
        }
    }

    Component {
        id: wallpaperCardComponent

        BaseCard {
            id: mainCard
            shadowEnabled: false
            anchors.fill: parent
            anchors.margins: Theme.cardMargin
            hasHeader: true
            headerIcon: "󰸉"
            headerTitle: "Wallpapers"

            readonly property int currentRealIndex: wallpaperPanel.wallpapers.length > 0
                ? (((grid.currentIndex % wallpaperPanel.wallpapers.length) + wallpaperPanel.wallpapers.length) % wallpaperPanel.wallpapers.length)
                : 0

            headerControls: [
                Rectangle {
                    implicitHeight: 20
                    implicitWidth: wpCountText.implicitWidth + 10
                    radius: 10
                    color: Qt.rgba(Theme.statusBlue.r, Theme.statusBlue.g, Theme.statusBlue.b, 0.2)
                    visible: wallpaperPanel.wallpapers.length > 0
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        id: wpCountText
                        anchors.centerIn: parent
                        text: (mainCard.currentRealIndex + 1) + " / " + wallpaperPanel.wallpapers.length
                        color: Theme.statusBlue
                        font.family: Theme.font
                        font.pixelSize: Math.round(Theme.fontSize * 0.7)
                        font.bold: true
                    }
                },

                HeaderButton {
                    visible: wallpaperPanel.wallpapers.length > 0
                    hasBorder: true
                    icon: "󰄬 Apply"
                    iconSize: Math.round(Theme.fontSize * 0.78)
                    onClicked: {
                        if (grid.currentItem && typeof grid.currentItem.applyWallpaper === "function") {
                            grid.currentItem.applyWallpaper();
                        }
                    }
                },

                HeaderButton {
                    icon: "󰅖"
                    iconSize: Theme.fontSize + 1
                    onClicked: wallpaperPanel.expanded = false
                }
            ]

            Item {
                id: carouselContainer
                anchors {
                    top: mainCard.headerBar.bottom
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    margins: Theme.cardPadding
                }
                clip: true

                ListView {
                    id: grid
                    anchors.fill: parent
                    clip: true
                    focus: true
                    orientation: ListView.Vertical
                    spacing: 16
                    cacheBuffer: 460

                    property int loopMultiplier: 400
                    property bool _syncing: false
                    model: wallpaperPanel.wallpapers.length > 0 ? wallpaperPanel.wallpapers.length * loopMultiplier : 0

                    function syncToWallpapers() {
                        var count = wallpaperPanel.wallpapers.length;
                        if (count <= 0) return;
                        _syncing = true;
                        var centerIdx = Math.floor(loopMultiplier / 2) * count + (wallpaperPanel.lastRealIndex % count);
                        currentIndex = centerIdx;
                        positionViewAtIndex(centerIdx, ListView.Center);
                        _syncing = false;
                    }

                    onCurrentIndexChanged: {
                        if (_syncing) return;
                        var count = wallpaperPanel.wallpapers.length;
                        if (count > 0) {
                            wallpaperPanel.lastRealIndex = ((currentIndex % count) + count) % count;
                            var half = Math.floor(loopMultiplier / 2) * count;
                            if (currentIndex <= count * 2) {
                                _syncing = true;
                                currentIndex += half;
                                positionViewAtIndex(currentIndex, ListView.Center);
                                _syncing = false;
                            } else if (currentIndex >= (loopMultiplier - 2) * count) {
                                _syncing = true;
                                currentIndex -= half;
                                positionViewAtIndex(currentIndex, ListView.Center);
                                _syncing = false;
                            }
                        }
                    }

                    Connections {
                        target: wallpaperPanel
                        function onWallpapersChanged() {
                            grid.syncToWallpapers();
                        }
                        function onExpandedChanged() {
                            if (wallpaperPanel.expanded) {
                                grid.forceActiveFocus();
                                grid.syncToWallpapers();
                            } else if (wallpaperPanel.wallpapers.length > 0) {
                                var count = wallpaperPanel.wallpapers.length;
                                wallpaperPanel.lastRealIndex = ((grid.currentIndex % count) + count) % count;
                            }
                        }
                    }

                    Component.onCompleted: {
                        syncToWallpapers();
                        if (wallpaperPanel.expanded) {
                            forceActiveFocus();
                        }
                    }

                    property real slotHeight: 230

                    preferredHighlightBegin: height / 2 - slotHeight / 2
                    preferredHighlightEnd: height / 2 + slotHeight / 2
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    snapMode: ListView.SnapToItem
                    highlightMoveDuration: Theme.verticalDuration

                    Keys.onEscapePressed: wallpaperPanel.expanded = false
                    Keys.onReturnPressed: {
                        if (currentItem && typeof currentItem.applyWallpaper === "function") {
                            currentItem.applyWallpaper();
                        }
                    }
                    Keys.onUpPressed: event => {
                        grid.decrementCurrentIndex();
                        event.accepted = true;
                    }
                    Keys.onDownPressed: event => {
                        grid.incrementCurrentIndex();
                        event.accepted = true;
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_PageUp) {
                            grid.currentIndex -= 3;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_PageDown) {
                            grid.currentIndex += 3;
                            event.accepted = true;
                        }
                    }

                    delegate: Item {
                        id: delegateRoot
                        width: grid.width
                        height: grid.slotHeight

                        readonly property int count: wallpaperPanel.wallpapers.length
                        readonly property int realIndex: count > 0 ? (((index % count) + count) % count) : 0
                        readonly property var entry: count > 0 ? wallpaperPanel.wallpapers[realIndex] : null
                        readonly property string fileName: entry ? entry.fileName : ""
                        readonly property string filePath: entry ? entry.filePath : ""
                        readonly property string thumbPath: entry ? entry.thumbPath : ""

                        property real itemCenter: y + height / 2
                        property real viewCenter: grid.contentY + grid.height / 2
                        property real centerDist: itemCenter - viewCenter
                        property real absCenterDist: Math.abs(centerDist)
                        property real outOfFocusDist: Math.max(0, absCenterDist - 25)
                        property real absDist: Math.min(1.0, outOfFocusDist / (height + grid.spacing))
                        property real effectiveNormDist: (centerDist < 0 ? -1 : 1) * absDist
                        readonly property bool isCurrent: index === grid.currentIndex

                        z: 100 - Math.round(absDist * 50)

                        function applyWallpaper() {
                            if (!delegateRoot.filePath) return;
                            applyProc.targetFile = delegateRoot.filePath;
                            applyProc.running = true;
                        }

                        Item {
                            id: delegateWrapper
                            width: 448
                            height: 224
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter

                            scale: 1.0 - 0.155 * delegateRoot.absDist
                                - Math.min(1.0, delegateRoot.absCenterDist / 70) * 0.038

                            transform: Translate {
                                y: -Math.pow(delegateRoot.effectiveNormDist, 3) * 52
                            }

                            Item {
                                id: cardContainer
                                anchors.fill: parent

                                OuterShadow {
                                    z: -1
                                    radius: Theme.cardItemRadius
                                    shadowEnabled: true
                                    shadowColor: delegateRoot.isCurrent ? Qt.rgba(0, 0, 0, 0.75) : Qt.rgba(0, 0, 0, 0.35)
                                    shadowBlur: delegateRoot.isCurrent ? 0.9 : 0.4
                                    shadowVerticalOffset: delegateRoot.isCurrent ? 5 : 2
                                    shadowHorizontalOffset: 0
                                    contactShadowOpacity: 0
                                }

                                Image {
                                    id: preview
                                    anchors.fill: parent
                                    sourceSize: Qt.size(448, 224)
                                    asynchronous: true
                                    smooth: true
                                    mipmap: false
                                    source: delegateRoot.thumbPath !== "" ? ("file://" + delegateRoot.thumbPath) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: false
                                }

                                ShaderEffect {
                                    id: previewMasked
                                    anchors.fill: parent
                                    fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                                    visible: preview.status === Image.Ready
                                    property var source: preview
                                    readonly property real _srcAspect: (preview.implicitWidth > 0 && preview.implicitHeight > 0) ? (preview.implicitWidth / preview.implicitHeight) : 1.0
                                    readonly property real _dstAspect: (width > 0 && height > 0) ? (width / height) : 1.0
                                    property vector2d itemSize: Qt.vector2d(width, height)
                                    property vector2d uvScale: _srcAspect > _dstAspect
                                        ? Qt.vector2d(_dstAspect / _srcAspect, 1.0)
                                        : Qt.vector2d(1.0, _srcAspect / _dstAspect)
                                    property real radius: Theme.cardItemRadius
                                    property real brightness: -delegateRoot.absDist * 0.35 + (mouseArea.containsMouse ? 0.04 : 0.0)
                                    property real contrast: -delegateRoot.absDist * 0.4
                                    opacity: 1.0 - 0.35 * delegateRoot.absDist
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    radius: Theme.cardItemRadius
                                    border.width: delegateRoot.isCurrent ? 2.5 : 2
                                    border.color: delegateRoot.isCurrent
                                        ? (mouseArea.containsMouse ? Qt.lighter(Theme.palette("light").base, 1.2) : Theme.palette("light").border)
                                        : (mouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.48) : Theme.palette("neutral").border)

                                    Behavior on border.color { ColorAnimation { duration: Theme.horizontalDuration } }
                                    Behavior on border.width { NumberAnimation { duration: Theme.horizontalDuration } }
                                }

                                Item {
                                    id: labelPill
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 10
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    height: 30
                                    width: Math.ceil(Math.min(parent.width - 32, pillRow.implicitWidth + 24) / 2) * 2
                                    opacity: Math.max(0.0, 1.0 - delegateRoot.absCenterDist / 50)
                                    visible: opacity > 0

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.cardButtonRadius
                                        color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.84)
                                        border.width: 1.5
                                        border.color: Qt.rgba(Theme.palettePaper.r, Theme.palettePaper.g, Theme.palettePaper.b, 0.35)
                                    }

                                    RowLayout {
                                        id: pillRow
                                        anchors.centerIn: parent
                                        width: Math.min(parent.width - 20, implicitWidth)
                                        spacing: 6

                                        Text {
                                            text: "󰸉"
                                            color: Theme.statusBlue
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize - 1
                                            font.bold: true
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        Text {
                                            id: fileNameText
                                            Layout.fillWidth: true
                                            text: delegateRoot.fileName
                                            color: Theme.textPrimary
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize - 2
                                            font.bold: true
                                            elide: Text.ElideMiddle
                                            horizontalAlignment: Text.AlignHCenter
                                            Layout.alignment: Qt.AlignVCenter
                                        }
                                    }
                                }

                                MouseArea {
                                    id: mouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (grid.currentIndex !== index) {
                                            grid.currentIndex = index;
                                        } else {
                                            delegateRoot.applyWallpaper();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: function(wheel) {
                        if (wheel.angleDelta.y > 0) {
                            grid.decrementCurrentIndex();
                        } else if (wheel.angleDelta.y < 0) {
                            grid.incrementCurrentIndex();
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: wallpaperPanel.wallpapers.length === 0 && !thumbSyncProc.running
                    spacing: 8

                    Text {
                        text: "󰸉"
                        font.family: Theme.font
                        font.pixelSize: 32
                        color: Theme.textPrimary
                        opacity: 0.35
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "No wallpapers found"
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        color: Theme.textPrimary
                        opacity: 0.65
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }

    Process {
        id: applyProc
        property string targetFile: ""
        command: [
            "bash",
            "-c",
            "read -r MONITOR W H < <(hyprctl monitors -j | jq -r '.[] | select(.focused == true) | \"\\(.name) \\(.width) \\(.height)\"'); " +
            "CONF_DIR=\"$HOME/.config/hypr\"; " +
            "LINK_NAME=\"$CONF_DIR/temps/wallpaper_$MONITOR\"; " +
            "mkdir -p \"$CONF_DIR/temps\"; " +
            "ln -sf \"$1\" \"$LINK_NAME\"; " +
            "SCALED=$(\"$HOME/.config/quickshell/scripts/WallpaperSetup/cache-wallpaper.sh\" scale-for-monitor \"$1\" \"$MONITOR\" \"$W\" \"$H\"); " +
            "[ -n \"$SCALED\" ] && [ -f \"$SCALED\" ] || SCALED=\"$1\"; " +
            "hyprctl hyprpaper wallpaper \"$MONITOR,$SCALED,cover\"; " +
            "\"$HOME/.config/quickshell/scripts/WallpaperSetup/init-hyprpaper.sh\" --config-only",
            "--",
            targetFile
        ]
        onRunningChanged: {
            if (!running) {
                wallpaperPanel.expanded = false;
            }
        }
    }
}
