import QtQuick
import QtQuick.Effects
import Quickshell.Widgets

ModuleButton {
    id: root
    clip: false

    property bool hasScaleAnimation: true
    property real normalScale: 1.0
    property real hoverScale: 0.95
    property real pressedScale: 0.90

    property alias pill: pillBg
    property alias pillContent: _pillCustomContent.data
    readonly property real pillScale: pillBg.scale
    readonly property real textImplicitWidth: _pillTextItem.implicitWidth

    property real percent: 0
    property bool animatePercent: true
    property string pillText: ""
    property int pillTextFontSize: Theme.fontSize - 1

    property string pillVariant: root.variant
    readonly property var pillPal: Theme.palette(pillVariant)
    property real pillColorOpacity: root.colorOpacity

    property var pillFillColor: null
    property var pillTrackColor: null
    property var pillBorderColor: null
    property int pillBorderWidth: 0

    property real gradientOpacityTop: !root.expanded ? 0.98 : 0.68
    property real gradientOpacityMid: !root.expanded ? 0.88 : 0.58
    property real gradientOpacityBottom: !root.expanded ? 1.08 : 0.78

    // Keep targets un-animated so Behaviors do not cascade.
    readonly property color _targetFillColor: pillFillColor !== null ? pillFillColor : pillPal.pill
    readonly property color _targetTrackColor: pillTrackColor !== null ? pillTrackColor : Qt.darker(_targetFillColor, 1.5)
    readonly property color _targetBorderColor: {
        if (pillBorderColor !== null) return pillBorderColor
        if (root.expanded) return Qt.rgba(0, 0, 0, 0)
        return _withAlpha(pillPal.border, root.pillColorOpacity)
    }

    property color _fillColor: _targetFillColor
    property color _trackColor: _targetTrackColor
    property color _borderColor: _targetBorderColor

    Behavior on _fillColor   { ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
    Behavior on _trackColor  { ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
    Behavior on _borderColor { ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }

    function _withAlpha(c, alphaScale) {
        return Qt.rgba(c.r, c.g, c.b, c.a * alphaScale)
    }

    property int pillRadius: expanded ? pillExpandedRadius : Theme.pillCollapsedRadius
    property int pillExpandedRadius: Theme.pillExpandedRadius
    property int pillHeight: Theme.pillHeight
    property int pillPaddingH: expanded ? Theme.pillExpandedPaddingH : Theme.pillCollapsedPaddingH

    property bool shadowEnabled: true
    property color shadowColor: Qt.rgba(0, 0, 0, 1.0)
    property real shadowBlur: 1.0
    property real shadowVerticalOffset: 3
    property real shadowHorizontalOffset: 0
    property real contactShadowOpacity: 0.2
    property real contactShadowBlur: 4
    property real contactShadowSpread: 0.5
    property real contactShadowVerticalOffset: 1
    property real contactShadowHorizontalOffset: 0

    property string bgImageSource: ""
    property real bgImageOpacity: 0.35
    property real bgImageBrightness: 0.35
    property real bgImageContrast: 0.0
    property real bgImageDarkOverlayOpacity: 0.0

    expanded: false
    property int expandedTopMargin: Theme.pillExpandedMargin
    property int expandedBottomMargin: Theme.pillExpandedMargin

    property real pillTopLeftRadius: pillRadius
    property real pillTopRightRadius: pillRadius
    property real pillBottomLeftRadius: pillRadius
    property real pillBottomRightRadius: pillRadius

    Behavior on pillHeight {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
    }
    Behavior on pillPaddingH {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }
    Behavior on pillTopLeftRadius {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }
    Behavior on pillTopRightRadius {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }
    Behavior on pillBottomLeftRadius {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }
    Behavior on pillBottomRightRadius {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }

    property real animatedPercent: percent
    Behavior on animatedPercent {
        enabled: root.animatePercent
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
    }

    label: pillText
    textColor: "transparent"

    Rectangle {
        id: pillBg
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(0, parent.width - root.pillPaddingH)
        y: (root.expanded || parent.height > Theme.moduleHeight + 0.5) ? root.expandedTopMargin : Math.round((parent.height - root.pillHeight) / 2)
        height: (root.expanded || parent.height > Theme.moduleHeight + 0.5) ? Math.max(0, parent.height - root.expandedTopMargin - root.expandedBottomMargin) : root.pillHeight
        clip: false
        color: "transparent"

        topLeftRadius: root.pillTopLeftRadius
        topRightRadius: root.pillTopRightRadius
        bottomLeftRadius: root.pillBottomLeftRadius
        bottomRightRadius: root.pillBottomRightRadius

        transformOrigin: Item.Center
        scale: (!root.enabled || root.expanded || !root.hasScaleAnimation)
            ? root.normalScale
            : (root.pressed ? root.pressedScale : (root.hovered ? root.hoverScale : root.normalScale))

        Behavior on scale {
            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }

        // Outer-only contact shadow darkens the edge without darkening translucent pill fill.
        OuterShadow {
            id: contactShadow
            z: -2
            shadowEnabled: root.shadowEnabled && root.pillColorOpacity > 0.001 && root._targetTrackColor.a > 0.001
            ambientEnabled: false
            shadowColor: root.shadowColor
            contactShadowOpacity: root.contactShadowOpacity
            contactShadowBlur: root.contactShadowBlur
            contactShadowSpread: root.contactShadowSpread
            contactShadowVerticalOffset: root.contactShadowVerticalOffset
            contactShadowHorizontalOffset: root.contactShadowHorizontalOffset
            topLeftRadius: pillBg.topLeftRadius
            topRightRadius: pillBg.topRightRadius
            bottomLeftRadius: pillBg.bottomLeftRadius
            bottomRightRadius: pillBg.bottomRightRadius
        }

        Rectangle {
            id: background
            anchors.fill: parent
            z: -1
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius

            color: "transparent"
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: root._withAlpha(root._trackColor, root.pillColorOpacity * root.gradientOpacityTop) }
                GradientStop { position: 0.2; color: root._withAlpha(root._trackColor, root.pillColorOpacity * root.gradientOpacityMid) }
                GradientStop { position: 1.0; color: root._withAlpha(root._trackColor, root.pillColorOpacity * root.gradientOpacityBottom) }
            }

            layer.enabled: root.shadowEnabled
            layer.smooth: true
            layer.effect: MultiEffect {
                shadowEnabled: root.shadowEnabled
                shadowColor: root.shadowColor
                shadowBlur: root.shadowBlur
                shadowVerticalOffset: root.shadowVerticalOffset
                shadowHorizontalOffset: root.shadowHorizontalOffset
            }
        }

        // Unscaled mipmapped layer scales clipped thumbnail 1:1 with pillBg.scale.
        Item {
            id: _bgImgLayer
            anchors.fill: parent
            anchors.margins: root.pillBorderWidth
            visible: root.bgImageSource !== "" && opacity > 0
            opacity: root.expanded ? 0.0 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
            }

            layer.enabled: visible && width > 1 && height > 1
            layer.smooth: true
            layer.mipmap: true

            ClippingRectangle {
                id: _bgImgContainer
                anchors.fill: parent
                color: "transparent"

                topLeftRadius: Math.max(0, pillBg.topLeftRadius - root.pillBorderWidth)
                topRightRadius: Math.max(0, pillBg.topRightRadius - root.pillBorderWidth)
                bottomLeftRadius: Math.max(0, pillBg.bottomLeftRadius - root.pillBorderWidth)
                bottomRightRadius: Math.max(0, pillBg.bottomRightRadius - root.pillBorderWidth)

                Image {
                    id: _bgImg
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: root.bgImageSource
                    sourceSize.width: 300
                    asynchronous: true
                    smooth: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: _bgImg
                    autoPaddingEnabled: false
                    opacity: root.bgImageOpacity
                    brightness: root.bgImageBrightness
                    contrast: root.bgImageContrast
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root.bgImageDarkOverlayOpacity > 0
                    color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, root.bgImageDarkOverlayOpacity)
                }
            }
        }

        Item {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            visible: !root.expanded && root.animatedPercent > 0
            width: parent.width * (Math.min(Math.max(root.animatedPercent, 0), 100) / 100)
            clip: true

            Rectangle {
                width: pillBg.width
                height: pillBg.height
                topLeftRadius: pillBg.topLeftRadius
                topRightRadius: pillBg.topRightRadius
                bottomLeftRadius: pillBg.bottomLeftRadius
                bottomRightRadius: pillBg.bottomRightRadius

                color: "transparent"
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: root._withAlpha(root._fillColor, root.pillColorOpacity * root.gradientOpacityTop) }
                    GradientStop { position: 0.2; color: root._withAlpha(root._fillColor, root.pillColorOpacity * root.gradientOpacityMid) }
                    GradientStop { position: 1.0; color: root._withAlpha(root._fillColor, root.pillColorOpacity * root.gradientOpacityBottom) }
                }
            }
        }


        // Render border above track and fill.
        Rectangle {
            anchors.fill: parent
            visible: root.pillBorderWidth > 0 && root._borderColor.a > 0.001
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            color: "transparent"
            border.color: root._borderColor
            border.width: root.pillBorderWidth
        }

        Text {
            id: _pillTextItem
            anchors.fill: parent
            text: root.pillText
            color: root.pillPal.text
            font.family: Theme.font
            font.pixelSize: root.pillTextFontSize
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: root.expanded ? 0.0 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: root.expanded ? Math.round(Theme.verticalDuration / 2) : Theme.verticalDuration; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
            }
        }

        Item {
            id: _pillCustomContent
            anchors.fill: parent
            z: 6
            visible: children.length > 0
            enabled: opacity > 0
            opacity: root.expanded ? 0.0 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: root.expanded ? Math.round(Theme.verticalDuration / 2) : Theme.verticalDuration; easing.type: Easing.OutCubic }
            }
        }
    }
}
