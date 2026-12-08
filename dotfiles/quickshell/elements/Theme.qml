pragma Singleton
import QtQuick

QtObject {
    id: theme
    // ── Divider-anchored palette seed ───────────────────────────────
    readonly property color palettePaper:        '#e5c2f7'
    readonly property color paletteInk:          '#1f1f1f'

    // ── Base colors ──────────────────────────────────────────────────
    readonly property color textPrimary:  palettePaper
    readonly property color textDark:     paletteInk
    // status colors
    readonly property color statusGreen:   "#a0e0a0"
    readonly property color statusRed:     "#e09090"
    readonly property color statusBlue:      "#80b0ff"
    readonly property color statusYellow:    "#e0d080"
    readonly property color statusDisabled:     Qt.rgba(palettePaper.r * 0.7, palettePaper.g * 0.7, palettePaper.b * 0.7, 0.7)

    readonly property color divider:        Qt.rgba(1,1,1,0.12)
    readonly property color cardBorder:     Qt.rgba(palettePaper.r, palettePaper.g, palettePaper.b, 0.22)

    // ── Variant palettes ─────────────────────────────────────────────
    // Each variant defines its core identity (base, text, border, pill).
    // Elements derive interactive/surface colors from these palette tokens without checking variant strings.
    // Use as: Theme.palette("light") or Theme.light
    readonly property QtObject dark: QtObject {
        readonly property color base:   theme.paletteInk
        readonly property color text:   theme.palettePaper
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.7)
        readonly property color pill:   Qt.darker(theme.palettePaper, 2.0)
    }

    readonly property QtObject neutral: QtObject {
        readonly property color base:   Qt.rgba(1, 1, 1, 0.22)
        readonly property color text:   theme.palettePaper
        readonly property color border: Qt.rgba(1, 1, 1, 0.24)
        readonly property color pill:   Qt.rgba(0.5, 0.5, 0.5, 0.75)
    }

    readonly property QtObject light: QtObject {
        readonly property color base:   theme.palettePaper
        readonly property color text:   theme.paletteInk
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.8)
        readonly property color pill:   Qt.darker(base, 1.4)
    }

    readonly property QtObject red: QtObject {
        readonly property color base:   "#e17580"
        readonly property color text:   "#2a202f"
        readonly property color border: Qt.darker(theme.statusRed, 1.2)
        readonly property color pill:   Qt.darker(base, 1.4)
    }

    readonly property QtObject blue: QtObject {
        readonly property color base:   theme.statusBlue
        readonly property color text:   theme.paletteInk
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.8)
        readonly property color pill:   Qt.darker(base, 1.4)
    }

    readonly property QtObject green: QtObject {
        readonly property color base:   theme.statusGreen
        readonly property color text:   theme.paletteInk
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.8)
        readonly property color pill:   Qt.darker(base, 1.4)
    }

    readonly property QtObject yellow: QtObject {
        readonly property color base:   theme.statusYellow
        readonly property color text:   theme.paletteInk
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.8)
        readonly property color pill:   Qt.darker(base, 1.4)
    }

    readonly property QtObject transparent: QtObject {
        readonly property color base:   Qt.rgba(0, 0, 0, 0)
        readonly property color text:   theme.palettePaper
        readonly property color border: Qt.rgba(0, 0, 0, 0)
        readonly property color pill:   Qt.rgba(0, 0, 0, 0)
    }

    // Helper: resolve a variant name string → palette object
    function palette(name) {
        if (name === "light")       return theme.light
        if (name === "red")         return theme.red
        if (name === "blue")        return theme.blue
        if (name === "green")       return theme.green
        if (name === "yellow")      return theme.yellow
        if (name === "neutral")     return theme.neutral
        if (name === "transparent") return theme.transparent
        return theme.dark
    }

    // Helper: perceptual Rec.709 luminance of a color's RGB channels (0..1)
    function luminance(c) {
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    // Helper: readable foreground text color over an opaque surface of color `c`
    function contrastText(c) {
        if (c.a <= 0.001) return theme.textPrimary
        return luminance(c) > 0.45 ? theme.paletteInk : theme.palettePaper
    }

    // Helper: smoked-glass tint composited over paletteInk (shared by BaseCard & ListButton)
    function glassColor(tint, tintAlpha, inkAlpha) {
        if (tint.a <= 0.001) return Qt.rgba(0, 0, 0, 0)
        var a = tintAlpha + inkAlpha * (1.0 - tintAlpha)
        if (a <= 0.001) return Qt.rgba(0, 0, 0, 0)
        var w = inkAlpha * (1.0 - tintAlpha)
        return Qt.rgba(
            (tint.r * tintAlpha + theme.paletteInk.r * w) / a,
            (tint.g * tintAlpha + theme.paletteInk.g * w) / a,
            (tint.b * tintAlpha + theme.paletteInk.b * w) / a,
            a
        )
    }

    // Helper: deterministic name hash -> harmonized accent color (shared by BorderProgressIndicator & NotificationCenter)
    function hashHue(name) {
        var s = (name || "app").trim().toLowerCase()
        var h = 2166136261
        for (var i = 0; i < s.length; ++i) {
            h ^= s.charCodeAt(i)
            h = Math.imul(h, 16777619)
        }
        // Golden-ratio scatter mapped outside the critical-red zone (~332°..22°)
        var frac = ((h >>> 0) * 0.61803398875) % 1.0
        return 0.065 + frac * 0.855
    }

    function harmonizeHue(hue, vivid) {
        var h = ((hue % 1.0) + 1.0) % 1.0
        // Nudge pure red slightly aside so non-critical apps stay distinct from critical alerts
        if (h > 0.935) h = 0.915
        else if (h < 0.045) h = 0.058

        var c = Qt.hsla(h, vivid ? 0.85 : 0.54, vivid ? 0.64 : 0.58, 1.0)
        // Perceptual Rec.709 luminance normalization so yellow/green/cyan match blue/violet weight
        var lum = theme.luminance(c)
        var targetLum = vivid ? 0.58 : 0.42
        var scale = lum > 0.001 ? Math.pow(targetLum / lum, 0.78) : 1.0
        var r = Math.max(0, Math.min(1, c.r * scale))
        var g = Math.max(0, Math.min(1, c.g * scale))
        var b = Math.max(0, Math.min(1, c.b * scale))

        // Gently anchor toward theme.palettePaper so every hue shares the shell's palette tone
        var p = theme.palettePaper
        var mix = vivid ? 0.06 : 0.12
        return Qt.rgba(
            r * (1 - mix) + p.r * mix,
            g * (1 - mix) + p.g * mix,
            b * (1 - mix) + p.b * mix,
            1.0
        )
    }

    function hashedAccent(name, vivid) {
        return theme.harmonizeHue(theme.hashHue(name), vivid)
    }

    // Helper: level-aware battery icon glyph (shared by BatteryBadge & ConnectionsModule)
    function batteryIcon(pct, isCharging) {
        if (isCharging) return "󰂄"
        if (pct >= 90) return "󰁹"
        if (pct >= 80) return "󰂂"
        if (pct >= 70) return "󰂁"
        if (pct >= 60) return "󰂀"
        if (pct >= 50) return "󰁿"
        if (pct >= 40) return "󰁾"
        if (pct >= 30) return "󰁽"
        if (pct >= 20) return "󰁼"
        if (pct >= 10) return "󰁻"
        if (pct >= 0)  return "󰁺"
        return "󰂎"
    }

    // ── Typography ───────────────────────────────────────────────────
    readonly property string font: "RobotoMono Nerd Font Propo"
    readonly property int    fontSize:  14

    // ── Module sizing ────────────────────────────────────────────────
    readonly property real moduleHeight: 36
    readonly property real listHeight: 50
    readonly property real moduleOpacity: 0.85
    readonly property int moduleEdgeRadius: 18
    readonly property real bezierCircleK: 0.44771525
    readonly property real inverseRadiusSideRatio: 0.45 // protruding-side arm length ratio
    readonly property real inverseRadiusBaseRatio: 0.075 // base-edge arm length ratio
    readonly property real inverseRadiusBaseCurveMin: 0.45 // minimum base tangent ratio

    function inverseRadiusSide(sideLength, maxLength, minRadius) {
        var r = (minRadius !== undefined) ? minRadius : theme.moduleEdgeRadius
        var target = Math.max(sideLength * theme.inverseRadiusSideRatio, r)
        return (maxLength !== undefined && maxLength >= 0) ? Math.min(target, Math.max(0, maxLength)) : target
    }

    function inverseRadiusBase(sideLength, minRadius) {
        var r = (minRadius !== undefined) ? minRadius : theme.moduleEdgeRadius
        return Math.max(sideLength * theme.inverseRadiusBaseRatio, r)
    }

    function inverseRadiusSmoothTolerance(longArm, minRadius) {
        var r = (minRadius !== undefined) ? minRadius : theme.moduleEdgeRadius
        return longArm > r ? (theme.bezierCircleK * r / longArm) : theme.bezierCircleK
    }

    function inverseRadiusBaseTolerance(baseArm, longArm) {
        if (longArm <= 0.1 || baseArm <= 0.1) return theme.bezierCircleK
        var ratio = Math.max(theme.inverseRadiusBaseCurveMin, Math.min(1.0, baseArm / longArm))
        return theme.bezierCircleK * ratio
    }

    // ── Pill & Expanded Module Radii (Master Parameters) ─────────────
    readonly property int  pillHeight:                moduleHeight - 10
    readonly property int  pillCollapsedRadius:       pillHeight / 2
    readonly property int  pillCollapsedPaddingH:     10
    readonly property int  closeButtonRadius:         pillCollapsedRadius

    // Master outer radius & layer paddings — inner radii are derived concentrically (outerRadius - padding)
    readonly property int  expandedModuleRadius:      36
    readonly property int  pillExpandedMargin:        5
    readonly property int  pillExpandedPaddingH:      pillExpandedMargin * 2
    readonly property int  pillExpandedRadius:        Math.max(0, expandedModuleRadius - pillExpandedMargin)

    // ── Card & Inner Element Radii (Concentric) ──────────────────────
    readonly property int  cardMargin:                10
    readonly property int  dropdownMargin:            pillExpandedMargin + cardMargin
    readonly property int  cardPadding:               10
    readonly property int  cardItemPadding:           8

    readonly property int  cardRadius:                Math.max(0, pillExpandedRadius - cardMargin)
    readonly property real cardHeaderHeight:          cardRadius * 2
    readonly property int  cardItemRadius:            Math.max(0, cardRadius - cardPadding)
    readonly property int  cardItemIconInverseRadius: cardItemRadius
    readonly property int  cardButtonRadius:          cardItemRadius
    readonly property int  sliderRadius:              Math.max(4, cardItemRadius - cardItemPadding)
    readonly property int  innerElementRadius:        Math.max(4, cardItemRadius - cardItemPadding)

    // ── Animations ─────────────────────────────────────────────────
    readonly property int verticalDuration: 200
    readonly property int horizontalDuration: verticalDuration
}
