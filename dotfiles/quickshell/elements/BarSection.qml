import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

Item {
    id: root

    property string edge: "left" // "left" | "right"
    property var shadowEffect: null
    property int shadowPadding: 32

    default property alias content: _row.data
    property alias row: _row

    anchors.top: parent ? parent.top : undefined
    anchors.left: (edge === "left" && parent) ? parent.left : undefined
    anchors.right: (edge === "right" && parent) ? parent.right : undefined

    readonly property real _padLeft: {
        if (edge !== "right") return 0
        var m = 0, ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            var fb = ch[i].flowingBackground
            if (fb && fb.leftTopRadiusX > m) m = fb.leftTopRadiusX
        }
        return Math.ceil(m) + shadowPadding
    }

    readonly property real _padRight: {
        if (edge !== "left") return 0
        var m = 0, ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            var fb = ch[i].flowingBackground
            if (fb && fb.rightTopRadiusX > m) m = fb.rightTopRadiusX
        }
        return Math.ceil(m) + shadowPadding
    }

    readonly property real _padBottom: {
        var m = 0, ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            var fb = ch[i].flowingBackground
            if (fb) {
                if (fb.leftBottomRadiusY > m) m = fb.leftBottomRadiusY
                if (fb.rightBottomRadiusY > m) m = fb.rightBottomRadiusY
            }
        }
        return Math.ceil(m) + shadowPadding
    }

    width: _row.width + _padLeft + _padRight
    height: _row.height + _padBottom

    layer.enabled: shadowEffect !== null
    layer.effect: shadowEffect

    readonly property var _expandableChildren: {
        var out = [], ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            if (ch[i].flowingBackground !== undefined) out.push(ch[i])
        }
        return out
    }

    readonly property var _rectChildren: {
        var out = [], ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            if (ch[i].flowingBackground === undefined) out.push(ch[i])
        }
        return out
    }

    function _syncChildren() {
        var ch = _row.children
        for (var i = 0; i < ch.length; ++i) {
            if (ch[i].renderBackgroundLocally !== undefined) {
                ch[i].renderBackgroundLocally = false
            }
        }
    }

    Component.onCompleted: _syncChildren()

    // Unified opaque-merged background layer (alpha = 1.0 shapes flattened before Theme.moduleOpacity)
    Item {
        anchors.fill: parent
        z: 0
        opacity: Theme.moduleOpacity
        layer.enabled: true
        layer.smooth: true

        Repeater {
            model: root._rectChildren
            delegate: Rectangle {
                required property var modelData
                readonly property bool hasAdaptive: modelData.colorAdaptive !== undefined
                x: _row.x + modelData.x
                y: _row.y + modelData.y
                width: modelData.width
                height: modelData.height
                visible: modelData.visible && modelData.width > 0.1
                color: hasAdaptive
                    ? (modelData.colorAdaptive.a > 0.001
                        ? Qt.rgba(modelData.colorAdaptive.r, modelData.colorAdaptive.g, modelData.colorAdaptive.b, 1.0)
                        : "transparent")
                    : Theme.dark.base
                Behavior on color {
                    enabled: hasAdaptive
                    ColorAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
                }
            }
        }

        Repeater {
            model: root._expandableChildren
            delegate: Shape {
                required property var modelData
                x: _row.x + modelData.x
                y: _row.y + modelData.y
                z: modelData.z
                visible: modelData.visible
                antialiasing: true
                smooth: true
                asynchronous: false
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: modelData.flowingBackground.animatedColor.a > 0.001
                        ? Qt.rgba(
                            modelData.flowingBackground.animatedColor.r,
                            modelData.flowingBackground.animatedColor.g,
                            modelData.flowingBackground.animatedColor.b,
                            1.0
                        )
                        : "transparent"
                    strokeColor: "transparent"
                    strokeWidth: 0
                    PathSvg { path: modelData.flowingBackground.pathData }
                }
            }
        }
    }

    RowLayout {
        id: _row
        readonly property bool isBarRow: true
        z: 1
        spacing: 0
        anchors.top: parent.top
        anchors.left: root.edge === "left" ? parent.left : undefined
        anchors.right: root.edge === "right" ? parent.right : undefined
        onChildrenChanged: root._syncChildren()
    }
}
