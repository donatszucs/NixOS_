import QtQuick
import QtQuick.Layouts
import ".."
import "../../services"

Item {
    id: root
    property string text: ""
    property real textMaxWidth: 160
    property color textColor: Theme.textPrimary
    property string fontFamily: Theme.font
    property int pixelSize: Theme.fontSize
    property bool fontBold: true
    property int horizontalAlignment: Text.AlignLeft
    property bool forceHovered: false
    property bool autoScroll: false
    readonly property bool isHovered: hover.hovered || forceHovered || autoScroll
    readonly property bool hovered: isHovered

    TextMetrics {
        id: metrics
        font: visibleText.font
        text: root.text
    }

    readonly property real fullTextWidth: Math.ceil(Math.max(metrics.advanceWidth, metrics.boundingRect.width))
    readonly property bool needsScroll: root.width > 0 && fullTextWidth > root.width

    implicitHeight: visibleText.implicitHeight
    implicitWidth: Math.min(fullTextWidth + 10, root.textMaxWidth)
    Layout.preferredWidth: implicitWidth
    Layout.maximumWidth: root.textMaxWidth
    Layout.fillWidth: true
    Layout.alignment: Qt.AlignVCenter
    clip: true

    HoverHandler { id: hover }

    NumberAnimation {
        id: resetAnim
        target: visibleText
        property: "x"
        to: 0
        duration: 250
        easing.type: Easing.OutCubic
    }

    onTextChanged: {
        resetAnim.stop()
        visibleText.x = 0
    }

    Text {
        id: visibleText
        text: root.text
        color: root.textColor
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
        font.bold: root.fontBold
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: root.horizontalAlignment

        readonly property bool isScrolling: (root.isHovered && root.needsScroll) || resetAnim.running
        width: isScrolling ? root.fullTextWidth : root.width
        elide: isScrolling ? Text.ElideNone : Text.ElideRight
    }

    SequentialAnimation {
        id: marqueeAnim
        running: root.isHovered && root.needsScroll && !SharedState.vramSavingMode
        loops: Animation.Infinite

        onRunningChanged: {
            if (running) {
                resetAnim.stop()
            } else if (visibleText.x !== 0) {
                resetAnim.restart()
            }
        }

        PauseAnimation { duration: 250 }
        NumberAnimation {
            target: visibleText
            property: "x"
            from: 0
            to: -Math.max(0, root.fullTextWidth - root.width)
            duration: Math.max(1200, Math.max(0, root.fullTextWidth - root.width) * 30)
            easing.type: Easing.Linear
        }
        PauseAnimation { duration: 500 }
        NumberAnimation {
            target: visibleText
            property: "x"
            to: 0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }
}
