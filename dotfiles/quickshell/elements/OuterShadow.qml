// Reusable outer-only analytic drop shadow (ambient + optional tight contact layer).
// Masks out the target interior so translucent surfaces are never darkened from behind.
import QtQuick
import QtQuick.Effects

Loader {
    id: root

    // Target dimensions (defaults to parent)
    property real targetWidth: parent ? parent.width : 0
    property real targetHeight: parent ? parent.height : 0

    // Per-corner radii (clamped internally to half width/height)
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius

    // Shared enable & color
    property bool shadowEnabled: true
    property color shadowColor: Qt.rgba(0, 0, 0, 0.85)

    // Soft ambient outer shadow (disable if the target already renders its own ambient shadow)
    property bool ambientEnabled: true
    property real shadowBlur: 1.0
    property real shadowSpread: 0
    property real shadowVerticalOffset: 3
    property real shadowHorizontalOffset: 0

    // Tight contact outer shadow hugging the edge
    property real contactShadowOpacity: 0.2
    property real contactShadowBlur: 4
    property real contactShadowSpread: 0.5
    property real contactShadowVerticalOffset: 1
    property real contactShadowHorizontalOffset: 0

    readonly property bool _hasAmbient: ambientEnabled && shadowColor.a > 0.001
    readonly property bool _hasContact: contactShadowOpacity > 0.001 && shadowColor.a > 0.001

    readonly property real _ambientBlurPx: Math.max(4, shadowBlur * 10)
    readonly property real _ambientExtent: _hasAmbient
        ? (_ambientBlurPx + Math.abs(shadowSpread) + Math.max(Math.abs(shadowHorizontalOffset), Math.abs(shadowVerticalOffset)))
        : 0
    readonly property real _contactExtent: _hasContact
        ? (contactShadowBlur + Math.abs(contactShadowSpread) + Math.max(Math.abs(contactShadowHorizontalOffset), Math.abs(contactShadowVerticalOffset)))
        : 0

    readonly property real pad: Math.ceil(Math.max(_ambientExtent, _contactExtent) + 4)

    readonly property real rTL: Math.max(0, Math.min(topLeftRadius, targetHeight / 2, targetWidth / 2))
    readonly property real rTR: Math.max(0, Math.min(topRightRadius, targetHeight / 2, targetWidth / 2))
    readonly property real rBL: Math.max(0, Math.min(bottomLeftRadius, targetHeight / 2, targetWidth / 2))
    readonly property real rBR: Math.max(0, Math.min(bottomRightRadius, targetHeight / 2, targetWidth / 2))

    active: shadowEnabled && (_hasAmbient || _hasContact)
    visible: active && targetWidth > 1 && targetHeight > 1
    z: -1

    x: -pad
    y: -pad
    width: targetWidth + pad * 2
    height: targetHeight + pad * 2

    sourceComponent: Item {
        Item {
            id: shadowSource
            anchors.fill: parent
            visible: false
            layer.enabled: root.visible
            layer.smooth: true

            RectangularShadow {
                visible: root._hasAmbient
                x: root.pad
                y: root.pad
                width: root.targetWidth
                height: root.targetHeight
                offset.x: root.shadowHorizontalOffset
                offset.y: root.shadowVerticalOffset
                topLeftRadius: root.rTL
                topRightRadius: root.rTR
                bottomLeftRadius: root.rBL
                bottomRightRadius: root.rBR
                blur: root._ambientBlurPx
                spread: root.shadowSpread
                color: root.shadowColor
            }

            RectangularShadow {
                visible: root._hasContact
                x: root.pad
                y: root.pad
                width: root.targetWidth
                height: root.targetHeight
                offset.x: root.contactShadowHorizontalOffset
                offset.y: root.contactShadowVerticalOffset
                topLeftRadius: root.rTL
                topRightRadius: root.rTR
                bottomLeftRadius: root.rBL
                bottomRightRadius: root.rBR
                blur: root.contactShadowBlur
                spread: root.contactShadowSpread
                color: Qt.rgba(root.shadowColor.r, root.shadowColor.g, root.shadowColor.b, root.shadowColor.a * root.contactShadowOpacity)
            }
        }

        Item {
            id: shadowCutout
            anchors.fill: parent
            visible: false
            layer.enabled: root.visible
            layer.smooth: true
            layer.samples: 4

            Rectangle {
                x: root.pad
                y: root.pad
                width: root.targetWidth
                height: root.targetHeight
                topLeftRadius: root.rTL
                topRightRadius: root.rTR
                bottomLeftRadius: root.rBL
                bottomRightRadius: root.rBR
                color: "white"
                antialiasing: true
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: shadowSource
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: shadowCutout
            maskInverted: true
        }
    }
}
