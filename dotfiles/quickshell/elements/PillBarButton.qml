import QtQuick
import QtQuick.Effects
import Quickshell.Widgets

ModuleButton {
    id: root
    clip: false

    // ── Pill Scale & Hover/Press Animation (matching HeaderButton) ───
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
    property var pillPal: Theme.palette(pillVariant)
    readonly property color _derivedPillFill: {
        if (pillPal.base.a <= 0.001) return Qt.rgba(0, 0, 0, 0)
        if (pillVariant === "dark")  return Qt.darker(Theme.palettePaper, 2.0)
        if (pillPal.base.a < 0.95)   return Qt.rgba(0.5, 0.5, 0.5, 0.5)
        if (pillVariant === "red")   return Qt.rgba(1, 1, 1, 0.2)
        return Qt.darker(pillPal.base, 1.4)
    }
    readonly property color _derivedPillBorder: {
        if (pillPal.base.a <= 0.001) return Qt.rgba(0, 0, 0, 0)
        return pillVariant === "light" ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.2)
    }
    property int pillRadius: expanded ? pillExpandedRadius : Theme.pillCollapsedRadius
    property int pillExpandedRadius: Theme.pillExpandedRadius
    property int pillHeight: Theme.pillHeight
    property int pillPaddingH: expanded ? Theme.pillExpandedPaddingH : Theme.pillCollapsedPaddingH
    property real pillColorOpacity: root.colorOpacity 
    property var pillBorderColor: null
    property int pillBorderWidth: 0
    readonly property color effectiveBorderColor: pillBorderColor !== null
        ? pillBorderColor
        : Qt.rgba(root._derivedPillBorder.r, root._derivedPillBorder.g, root._derivedPillBorder.b, root._derivedPillBorder.a * root.pillColorOpacity * gradientOpacityBorder)
    property var pillFillColor: null
    readonly property color effectiveFillColor: pillFillColor !== null
        ? pillFillColor
        : root._derivedPillFill

    // ── Shadow configuration ─────────────────────────────────────────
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

    property real gradientOpacityBorder: root.expanded ? 0.0 : 1.0
    property real gradientOpacityTop: pillVariant === "neutral" ? 0.9 : 0.78
    property real gradientOpacityMid: pillVariant === "neutral" ? 0.85 : 0.68
    property real gradientOpacityBottom: pillVariant === "neutral" ? 0.95 : 0.85

    property color gradientTop : root._derivedPillFill
    property color gradientMid : root._derivedPillFill
    property color gradientBottom : root._derivedPillFill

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

    // Smooth percentage animation
    property real animatedPercent: percent
    Behavior on animatedPercent {
        enabled: root.animatePercent
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
    }

    label: pillText
    textColor: "transparent"

    // Outer pill background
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

        // Tight outer-only contact shadow so the shadow starts darker right at the pill edge
        // without increasing the overall shadow footprint or darkening the translucent pill fill.
        Loader {
            id: contactShadowLoader
            active: root.shadowEnabled && root.contactShadowOpacity > 0 && root.pillColorOpacity > 0.001 && root.pillPal.base.a > 0.001
            visible: active && pillBg.width > 1 && pillBg.height > 1
            z: -2

            readonly property real rTL: Math.max(0, Math.min(pillBg.topLeftRadius, pillBg.height / 2, pillBg.width / 2))
            readonly property real rTR: Math.max(0, Math.min(pillBg.topRightRadius, pillBg.height / 2, pillBg.width / 2))
            readonly property real rBL: Math.max(0, Math.min(pillBg.bottomLeftRadius, pillBg.height / 2, pillBg.width / 2))
            readonly property real rBR: Math.max(0, Math.min(pillBg.bottomRightRadius, pillBg.height / 2, pillBg.width / 2))
            readonly property real pad: Math.ceil(
                root.contactShadowBlur
                + Math.abs(root.contactShadowSpread)
                + Math.max(Math.abs(root.contactShadowHorizontalOffset), Math.abs(root.contactShadowVerticalOffset))
                + 4
            )

            x: -pad
            y: -pad
            width: pillBg.width + pad * 2
            height: pillBg.height + pad * 2

            sourceComponent: Item {
                Item {
                    id: contactShadowSource
                    anchors.fill: parent
                    visible: false
                    layer.enabled: contactShadowLoader.visible
                    layer.smooth: true

                    RectangularShadow {
                        x: contactShadowLoader.pad
                        y: contactShadowLoader.pad
                        width: pillBg.width
                        height: pillBg.height
                        offset.x: root.contactShadowHorizontalOffset
                        offset.y: root.contactShadowVerticalOffset
                        topLeftRadius: contactShadowLoader.rTL
                        topRightRadius: contactShadowLoader.rTR
                        bottomLeftRadius: contactShadowLoader.rBL
                        bottomRightRadius: contactShadowLoader.rBR
                        blur: root.contactShadowBlur
                        spread: root.contactShadowSpread
                        color: Qt.rgba(root.shadowColor.r, root.shadowColor.g, root.shadowColor.b, root.shadowColor.a * root.contactShadowOpacity)
                    }
                }

                Item {
                    id: contactShadowCutout
                    anchors.fill: parent
                    visible: false
                    layer.enabled: contactShadowLoader.visible
                    layer.smooth: true

                    Rectangle {
                        x: contactShadowLoader.pad
                        y: contactShadowLoader.pad
                        width: pillBg.width
                        height: pillBg.height
                        topLeftRadius: contactShadowLoader.rTL
                        topRightRadius: contactShadowLoader.rTR
                        bottomLeftRadius: contactShadowLoader.rBL
                        bottomRightRadius: contactShadowLoader.rBR
                        color: "white"
                        antialiasing: true
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: contactShadowSource
                    autoPaddingEnabled: false
                    maskEnabled: true
                    maskSource: contactShadowCutout
                    maskInverted: true
                }
            }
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
            gradient: pillGradient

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

        Gradient {
            id: pillGradient
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: Qt.rgba(gradientTop.r, gradientTop.g, gradientTop.b, gradientTop.a * root.pillColorOpacity * gradientOpacityTop)
            }
            GradientStop {
                position: 0.2
                color: Qt.rgba(gradientMid.r, gradientMid.g, gradientMid.b, gradientMid.a * root.pillColorOpacity * gradientOpacityMid)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(gradientBottom.r, gradientBottom.g, gradientBottom.b, gradientBottom.a * root.pillColorOpacity * gradientOpacityBottom)
                Behavior on color {
                    ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
                }
            }
        }

        // Background album art image (collapsed only).
        // ClippingRectangle clips with an analytic, anti-aliased rounded-rect shader in the
        // item's own (scaled) space, so the edge always matches the pill outline.
        ClippingRectangle {
            id: _bgImgContainer
            anchors.fill: parent
            anchors.margins: root.pillBorderWidth
            color: "transparent"
            visible: root.bgImageSource !== "" && opacity > 0
            opacity: root.expanded ? 0.0 : 1.0

            topLeftRadius: Math.max(0, pillBg.topLeftRadius - root.pillBorderWidth)
            topRightRadius: Math.max(0, pillBg.topRightRadius - root.pillBorderWidth)
            bottomLeftRadius: Math.max(0, pillBg.bottomLeftRadius - root.pillBorderWidth)
            bottomRightRadius: Math.max(0, pillBg.bottomRightRadius - root.pillBorderWidth)

            Behavior on opacity {
                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
            }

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

        // Inner percentage fill (clipped linearly)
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
                    GradientStop {
                        position: 0.0
                        color: Qt.rgba(root.effectiveFillColor.r, root.effectiveFillColor.g, root.effectiveFillColor.b, root.effectiveFillColor.a * root.pillColorOpacity * root.gradientOpacityTop)
                    }
                    GradientStop {
                        position: 0.2
                        color: Qt.rgba(root.effectiveFillColor.r, root.effectiveFillColor.g, root.effectiveFillColor.b, root.effectiveFillColor.a * root.pillColorOpacity * root.gradientOpacityMid)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.rgba(root.effectiveFillColor.r, root.effectiveFillColor.g, root.effectiveFillColor.b, root.effectiveFillColor.a * root.pillColorOpacity * root.gradientOpacityBottom)
                        Behavior on color {
                            ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }


        // Overlay border so it displays evenly over both track and fill colors
        Rectangle {
            anchors.fill: parent
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            color: "transparent"
            border.color: root.effectiveBorderColor
            border.width: root.pillBorderWidth

            Behavior on border.color {
                ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
            }
        }

        // Text inside the pill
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

        // Custom collapsed content slot (fades out automatically when expanded)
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
