pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: theme

    property color _paper:  '#d7e0e2e7'
    property color _ink:    '#161616'
    property color _accent: '#d4b9ff'
    property color _green:  "#42be65"
    property color _red:    "#ee5396"
    property color _blue:   "#33b1ff"
    property color _yellow: "#ffe97b"

    // QtObject has no default property, so declare FileView as a named property.
    readonly property FileView _themeFile: FileView {
        path: Quickshell.env("HOME") + "/.config/theme/colors.json"
        blockLoading: false
        watchChanges: true
        onLoaded: theme._applyThemeFile()
        onFileChanged: reload()
        onTextChanged: theme._applyThemeFile()
    }

    function _applyThemeFile() {
        var text = theme._themeFile.text()
        if (!text || text.trim() === "") return
        try {
            var data = JSON.parse(text)
            if (typeof data.paper === "string")  theme._paper = data.paper
            if (typeof data.ink === "string")    theme._ink = data.ink
            if (typeof data.accent === "string") theme._accent = data.accent
            if (typeof data.green === "string")  theme._green = data.green
            if (typeof data.red === "string")    theme._red = data.red
            if (typeof data.blue === "string")   theme._blue = data.blue
            if (typeof data.yellow === "string") theme._yellow = data.yellow
        } catch (e) {
        }
    }

    readonly property color palettePaper:        theme._paper
    readonly property color paletteInk:          theme._ink
    readonly property color paletteAccent:       theme._accent

    readonly property color textPrimary:  palettePaper
    readonly property color textDark:     paletteInk
    readonly property color statusGreen:   theme._green
    readonly property color statusRed:     theme._red
    readonly property color statusBlue:      theme._blue
    readonly property color statusYellow:    theme._yellow
    readonly property color statusDisabled:     Qt.rgba(palettePaper.r * 0.7, palettePaper.g * 0.7, palettePaper.b * 0.7, 0.7)

    readonly property color divider:        Qt.rgba(1,1,1,0.12)
    readonly property color cardBorder:     Qt.rgba(paletteAccent.r, paletteAccent.g, paletteAccent.b, 0.24)

    // Elements derive interactive colors from palette tokens without checking variant names.
    readonly property QtObject dark: QtObject {
        readonly property color base:   theme.paletteInk
        readonly property color text:   theme.palettePaper
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.7)
        readonly property color pill:   Qt.darker(theme.paletteAccent, 1.9)
    }

    readonly property QtObject neutral: QtObject {
        readonly property color base:   Qt.rgba(1, 1, 1, 0.30)
        readonly property color text:   theme.palettePaper
        readonly property color border: Qt.rgba(1, 1, 1, 0.20)
        readonly property color pill:   base
    }

    readonly property QtObject light: QtObject {
        readonly property color base:   theme.paletteAccent
        readonly property color text:   theme.paletteInk
        readonly property color border: Qt.rgba(base.r, base.g, base.b, 0.8)
        readonly property color pill:   base
    }

    readonly property QtObject red: QtObject {
        readonly property color base:   theme.statusRed
        readonly property color text:   theme.paletteInk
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

    // Rec.709 luminance of RGB channels (0..1).
    function luminance(c) {
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    function contrastText(c) {
        if (c.a <= 0.001) return theme.textPrimary
        return luminance(c) > 0.45 ? theme.paletteInk : theme.palettePaper
    }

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

    function hashHue(name) {
        var s = (name || "app").trim().toLowerCase()
        var h = 2166136261
        for (var i = 0; i < s.length; ++i) {
            h ^= s.charCodeAt(i)
            h = Math.imul(h, 16777619)
        }
        // Golden-ratio scatter outside the critical-red zone (332°..22°).
        var frac = ((h >>> 0) * 0.61803398875) % 1.0
        return 0.065 + frac * 0.855
    }

    function harmonizeHue(hue, vivid) {
        var h = ((hue % 1.0) + 1.0) % 1.0
        // Keep non-critical app accents outside the critical red hue range.
        if (h > 0.935) h = 0.915
        else if (h < 0.045) h = 0.058

        var c = Qt.hsla(h, vivid ? 0.85 : 0.54, vivid ? 0.64 : 0.58, 1.0)
        // Normalize Rec.709 luminance so all hues have uniform perceptual weight.
        var lum = theme.luminance(c)
        var targetLum = vivid ? 0.58 : 0.42
        var scale = lum > 0.001 ? Math.pow(targetLum / lum, 0.78) : 1.0
        var r = Math.max(0, Math.min(1, c.r * scale))
        var g = Math.max(0, Math.min(1, c.g * scale))
        var b = Math.max(0, Math.min(1, c.b * scale))

        // Blend slightly toward palettePaper for palette consistency.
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

    readonly property string font: "RobotoMono Nerd Font Propo"
    readonly property int    fontSize:  14

    readonly property real moduleHeight: 36
    readonly property real listHeight: 50
    readonly property real moduleOpacity: 0.85
    readonly property color shadowColor:          Qt.rgba(0, 0, 0, 0.55)
    readonly property real  shadowAmbientOpacity: 0.65
    readonly property real  shadowBlurScale:      16.0
    readonly property real  shadowContactOpacity: 0.16
    readonly property real  shadowContactBlur:    6.0
    readonly property int moduleEdgeRadius: 18
    readonly property real bezierCircleK: 0.44771525
    readonly property real inverseRadiusSideRatio: 0.45 // Protruding-side arm length ratio.
    readonly property real inverseRadiusBaseRatio: 0.075 // Base-edge arm length ratio.
    readonly property real inverseRadiusBaseCurveMin: 0.45 // Minimum base tangent ratio.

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

    readonly property int  pillHeight:                moduleHeight - 10
    readonly property int  pillCollapsedRadius:       pillHeight / 2
    readonly property int  pillCollapsedPaddingH:     10
    readonly property int  closeButtonRadius:         pillCollapsedRadius

    // Derive inner radii concentrically (outerRadius - padding).
    readonly property int  expandedModuleRadius:      36
    readonly property int  pillExpandedMargin:        5
    readonly property int  pillExpandedPaddingH:      pillExpandedMargin * 2
    readonly property int  pillExpandedRadius:        Math.max(0, expandedModuleRadius - pillExpandedMargin)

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

    readonly property int verticalDuration: 200
    readonly property int horizontalDuration: verticalDuration
}
