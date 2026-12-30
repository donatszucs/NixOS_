// Mask out the target interior so shadows do not darken translucent surfaces.
import QtQuick
import ".."

Loader {
    id: root

    property real targetWidth: parent ? parent.width : 0
    property real targetHeight: parent ? parent.height : 0

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius

    property bool shadowEnabled: true
    property color shadowColor: Theme.shadowColor

    property bool ambientEnabled: true
    property real ambientOpacity: Theme.shadowAmbientOpacity
    property real shadowBlur: 1.0
    property real shadowSpread: 0
    property real shadowVerticalOffset: 3
    property real shadowHorizontalOffset: 0

    property real contactShadowOpacity: Theme.shadowContactOpacity
    property real contactShadowBlur: Theme.shadowContactBlur
    property real contactShadowSpread: 0.5
    property real contactShadowVerticalOffset: 1
    property real contactShadowHorizontalOffset: 0

    readonly property bool _hasAmbient: ambientEnabled && ambientOpacity > 0.001 && shadowColor.a > 0.001
    readonly property bool _hasContact: contactShadowOpacity > 0.001 && shadowColor.a > 0.001

    readonly property real _ambientBlurPx: Math.max(6, shadowBlur * Theme.shadowBlurScale)
    readonly property real _ambientExtent: _hasAmbient
        ? (_ambientBlurPx * 2.1 + Math.abs(shadowSpread) + Math.max(Math.abs(shadowHorizontalOffset), Math.abs(shadowVerticalOffset)))
        : 0
    readonly property real _contactExtent: _hasContact
        ? (contactShadowBlur * 2.1 + Math.abs(contactShadowSpread) + Math.max(Math.abs(contactShadowHorizontalOffset), Math.abs(contactShadowVerticalOffset)))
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

    sourceComponent: ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/outer_shadow.frag.qsb")

        property color shadowColor: root.shadowColor
        property vector4d radii: Qt.vector4d(root.rBR, root.rTR, root.rBL, root.rTL)
        property vector2d totalSize: Qt.vector2d(root.width, root.height)
        property vector2d halfSize: Qt.vector2d(root.targetWidth * 0.5, root.targetHeight * 0.5)
        property vector2d ambientOffset: Qt.vector2d(root.shadowHorizontalOffset, root.shadowVerticalOffset)
        property vector2d contactOffset: Qt.vector2d(root.contactShadowHorizontalOffset, root.contactShadowVerticalOffset)
        property real ambientBlur: root._ambientBlurPx
        property real ambientSpread: root.shadowSpread
        property real ambientEnabled: root._hasAmbient ? 1.0 : 0.0
        property real ambientOpacity: root.ambientOpacity
        property real contactBlur: root.contactShadowBlur
        property real contactSpread: root.contactShadowSpread
        property real contactOpacity: root._hasContact ? root.contactShadowOpacity : 0.0
    }
}
