// BorderProgressIndicator.qml — Reusable rounded-rectangle border trace indicator with glow & track
import QtQuick
import QtQuick.Shapes

Item {
    id: root

    // ── Progress & Animation ──────────────────────────────────────
    property real progress: 0.0
    property bool unwind: false
    property bool active: true
    property int fadeDuration: 160

    property bool animateProgress: false
    property int animationDuration: Theme.horizontalDuration
    property int animationEasing: Easing.Linear

    property real pulseBoost: 0.0
    property int pulseDuration: 320

    // ── Geometry & Radii ──────────────────────────────────────────
    property real inset: 1.0
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius

    // ── Stroke Styling ────────────────────────────────────────────
    property string colorKey: ""
    property bool vividColor: false
    property color accentColor: colorKey !== "" ? Theme.hashedAccent(colorKey, vividColor) : Theme.palettePaper
    Behavior on accentColor {
        ColorAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
    }
    property bool showTrack: true
    property color trackColor: accentColor
    property bool trimTrack: false
    property real trackWidth: 1.5
    property real glowWidth: 5.0
    property real coreWidth: 2.0
    property real trackOpacity: 0.13
    property real glowOpacity: 0.22
    property real coreOpacity: 0.85

    // ── Visibility & Transitions ──────────────────────────────────
    opacity: active ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation { duration: root.fadeDuration; easing.type: Easing.OutCubic }
    }
    visible: opacity > 0 && width > 6 && height > 6

    property real displayProgress: progress
    Behavior on displayProgress {
        enabled: root.animateProgress
        NumberAnimation { duration: root.animationDuration; easing.type: root.animationEasing }
    }

    function pulse() {
        _pulseAnim.restart()
    }

    function resetPulse() {
        _pulseAnim.stop()
        pulseBoost = 0.0
    }

    NumberAnimation {
        id: _pulseAnim
        target: root
        property: "pulseBoost"
        from: 1.0
        to: 0.0
        duration: root.pulseDuration
        easing.type: Easing.OutCubic
    }

    // ── Derived Geometry & Colors ─────────────────────────────────
    readonly property real _clampedProgress: Math.max(0.0, Math.min(1.0, displayProgress))
    readonly property bool _hasActiveStroke: _clampedProgress > 0.002
    readonly property real _trimStart: unwind ? (1.0 - _clampedProgress) : 0.0
    readonly property real _trimEnd: unwind ? 1.0 : _clampedProgress
    readonly property bool _hasUnfilledStroke: (1.0 - _clampedProgress) > 0.002
    readonly property bool _showTrackStroke: showTrack && (!trimTrack || _hasUnfilledStroke)
    readonly property real _trackTrimStart: !trimTrack ? 0.0 : (unwind ? 0.0 : (_hasActiveStroke ? _clampedProgress : 0.0))
    readonly property real _trackTrimEnd: !trimTrack ? 1.0 : (unwind ? (_hasActiveStroke ? (1.0 - _clampedProgress) : 1.0) : 1.0)

    readonly property real _pad: Math.ceil(Math.max(glowWidth, coreWidth, trackWidth) / 2) + 2
    readonly property real _x1: _pad + inset
    readonly property real _y1: _pad + inset
    readonly property real _x2: Math.max(_x1, _pad + width - inset)
    readonly property real _y2: Math.max(_y1, _pad + height - inset)
    readonly property real _cx: (_x1 + _x2) / 2
    readonly property real _maxR: Math.min((_x2 - _x1) / 2, (_y2 - _y1) / 2)

    readonly property real _rTL: Math.max(0, Math.min(topLeftRadius - inset, _maxR))
    readonly property real _rTR: Math.max(0, Math.min(topRightRadius - inset, _maxR))
    readonly property real _rBR: Math.max(0, Math.min(bottomRightRadius - inset, _maxR))
    readonly property real _rBL: Math.max(0, Math.min(bottomLeftRadius - inset, _maxR))

    readonly property color _trackColor: Qt.rgba(trackColor.r, trackColor.g, trackColor.b, trackOpacity)
    readonly property color _glowColor: Qt.rgba(
        accentColor.r,
        accentColor.g,
        accentColor.b,
        Math.min(1.0, glowOpacity + 0.24 * pulseBoost)
    )
    readonly property color _coreColor: Qt.rgba(
        accentColor.r + (1.0 - accentColor.r) * 0.35 * pulseBoost,
        accentColor.g + (1.0 - accentColor.g) * 0.35 * pulseBoost,
        accentColor.b + (1.0 - accentColor.b) * 0.35 * pulseBoost,
        Math.min(1.0, coreOpacity + (1.0 - coreOpacity) * pulseBoost)
    )

    component TracePath: ShapePath {
        fillColor: "transparent"
        startX: root._cx
        startY: root._y1

        PathLine { x: root._x2 - root._rTR; y: root._y1 }
        PathArc  { x: root._x2; y: root._y1 + root._rTR; radiusX: root._rTR; radiusY: root._rTR }
        PathLine { x: root._x2; y: root._y2 - root._rBR }
        PathArc  { x: root._x2 - root._rBR; y: root._y2; radiusX: root._rBR; radiusY: root._rBR }
        PathLine { x: root._x1 + root._rBL; y: root._y2 }
        PathArc  { x: root._x1; y: root._y2 - root._rBL; radiusX: root._rBL; radiusY: root._rBL }
        PathLine { x: root._x1; y: root._y1 + root._rTL }
        PathArc  { x: root._x1 + root._rTL; y: root._y1; radiusX: root._rTL; radiusY: root._rTL }
        PathLine { x: root._cx; y: root._y1 }
    }

    Shape {
        x: -root._pad
        y: -root._pad
        width: root.width + root._pad * 2
        height: root.height + root._pad * 2
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        smooth: true

        // 2x padded supersampled texture prevents Shape.CurveRenderer scaling artifacts
        // and gives clean trilinear filtering while parent scale animates on hover/press
        layer.enabled: root.visible && width > 1 && height > 1
        layer.smooth: true
        layer.mipmap: true
        layer.textureSize: Qt.size(
            Math.max(1, Math.min(2048, Math.round(width * 2))),
            Math.max(1, Math.min(2048, Math.round(height * 2)))
        )

        // Layer 1: Perimeter track (full or unfilled-only when trimTrack is enabled)
        TracePath {
            strokeWidth: root.trackWidth
            capStyle: ShapePath.FlatCap
            strokeColor: root._showTrackStroke ? root._trackColor : "transparent"
            trim.start: root._trackTrimStart
            trim.end: root._trackTrimEnd
        }

        // Layer 2: Soft glow under-stroke
        TracePath {
            strokeWidth: root.glowWidth
            capStyle: ShapePath.RoundCap
            strokeColor: root._hasActiveStroke ? root._glowColor : "transparent"
            trim.start: root._trimStart
            trim.end: root._trimEnd
        }

        // Layer 3: Crisp core stroke
        TracePath {
            strokeWidth: root.coreWidth
            capStyle: ShapePath.RoundCap
            strokeColor: root._hasActiveStroke ? root._coreColor : "transparent"
            trim.start: root._trimStart
            trim.end: root._trimEnd
        }
    }
}
