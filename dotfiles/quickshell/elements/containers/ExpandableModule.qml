import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import ".."
import "../../services"

ModuleButton {
    id: root

    property int expandedBottomLeftRadius:   Theme.expandedModuleRadius
    property int expandedBottomRightRadius:  Theme.expandedModuleRadius
    property int collapsedBottomLeftRadius:  0
    property int collapsedBottomRightRadius: 0
    property int collapsedPillRadius:        Theme.pillCollapsedRadius
    property int expandedPillRadius:         Theme.pillExpandedRadius

    // Corner styles: "side" | "bottom" | "top" | "none".
    property string leftCornerStyle:  "side"
    property string rightCornerStyle: "side"
    property int inverseCornerSize: Theme.moduleEdgeRadius
    property int topCornerRadius: inverseCornerSize
    property bool lockInverseRadiusWhenOpen: false
    property real _lockedExpandedHeight: -1
    readonly property real _radiusExpandedHeight:
        (lockInverseRadiusWhenOpen && _lockedExpandedHeight >= 0) ? _lockedExpandedHeight : expandedHeight
    readonly property bool hasProtrudingCorners: leftCornerStyle === "bottom" || rightCornerStyle === "bottom"
                                              || leftCornerStyle === "top"    || rightCornerStyle === "top"

    readonly property real expandedSideRadiusH: Theme.inverseRadiusBase(Math.max(0, _radiusExpandedHeight - Theme.moduleHeight), inverseCornerSize)
    property real screenEdgeGap: Theme.moduleEdgeRadius + _flowingBg.desiredSideRadiusX
    readonly property real leftEdgeGap:  (leftCornerStyle === "bottom"  || dropdownAlignment === "screenLeft")  ? 0 : screenEdgeGap
    readonly property real rightEdgeGap: (rightCornerStyle === "bottom" || dropdownAlignment === "screenRight") ? 0 : screenEdgeGap

    readonly property real _globalX: {
        if (!root.contentVisible) return 0
        var _rx = root.x
        var _px = root.parent ? root.parent.x : 0
        var _pw = root.parent ? root.parent.width : 0
        var _gpx = (root.parent && root.parent.parent) ? root.parent.parent.x : 0
        var win = root.Window.window
        var _ww = win ? win.width : 0
        void(_rx); void(_px); void(_pw); void(_gpx); void(_ww)
        if (!win) return 0
        try {
            var pt = root.mapToItem(null, 0, 0)
            return pt ? pt.x : 0
        } catch (e) {
            return 0
        }
    }

    readonly property bool touchesPhysicalLeftEdge:  contentVisible && root.Window.window !== null && (_globalX + _overlay.x <= 1)
    readonly property bool touchesPhysicalRightEdge: contentVisible && root.Window.window !== null && (_globalX + _overlay.x + _overlay.width >= root.Window.window.width - 1)

    property alias flowingBackground: _flowingBg
    readonly property Item activeRegion: (contentVisible || hasProtrudingCorners) ? _flowingBg : null

    property int cardWidth: 0
    property int titleBarHeight: useDefaultPill ? Theme.moduleHeight * 1.6 : 0

    property bool pillDropped: false
    property bool bodyExpanded: false
    readonly property bool _hasDropdownItems: root.dropdownComponent !== null ? _dropdownLoader.active : (_dropdownColumn.children.length > 1)
    property real expandedHeight: _hasDropdownItems
        ? (_dropdownColumn.implicitHeight + Theme.moduleHeight + titleBarHeight + Theme.dropdownMargin)
        : (Theme.moduleHeight * 2)
    property real _stage2Height: bodyExpanded ? Math.max(Theme.moduleHeight, expandedHeight - Theme.moduleHeight) : Theme.moduleHeight
    property real _radiusStage2Height: bodyExpanded ? Math.max(Theme.moduleHeight, _radiusExpandedHeight - Theme.moduleHeight) : Theme.moduleHeight
    implicitHeight: _headerPill.y + _stage2Height

    property bool shrinkEnabled: true
    property real naturalWidth: _headerPill.textImplicitWidth > 0
        ? Math.max(50, Math.round(_headerPill.textImplicitWidth + 38))
        : 50

    property int collapsedWidth: Math.round(naturalWidth > 0 ? naturalWidth : 50)
    implicitWidth: (root.bodyExpanded && shrinkEnabled) ? 100 : collapsedWidth

    property bool showCloseButton: shrinkEnabled
    property string closeButtonText: ""
    property real closeButtonWidth: root.width
    property real closeButtonHeight: Theme.pillHeight
    property real closeButtonRadius: Theme.closeButtonRadius
    property real closeButtonInverseRadius: Theme.closeButtonRadius

    clip: false
    noHoverColorChange: expanded || pillDropped
    noPressColorChange: expanded || pillDropped
    color: "transparent"

    // Keep active or collapsing overlay above RowLayout siblings.
    z: (SharedState.activeModule === root) ? 20 : (contentVisible ? 10 : 0)

    Item {
        id: _flowingBg
        z: 0

        property color animatedColor: (root.expanded || root.pillDropped) ? root.baseColor : root.colorAdaptive
        Behavior on animatedColor {
            ColorAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }

        readonly property real overlayHeight: Math.max(0, root.height - Theme.moduleHeight)
        readonly property bool isExpanded: root.contentVisible
        readonly property bool hasLeftSideCorner:  isExpanded && overlayHeight > 0.1 && root.leftCornerStyle === "side"  && _overlay.x <= 0.1 && !root.touchesPhysicalLeftEdge
        readonly property bool hasRightSideCorner: isExpanded && overlayHeight > 0.1 && root.rightCornerStyle === "side" && (_overlay.x + _overlay.width) >= root.width - 0.1 && !root.touchesPhysicalRightEdge
        readonly property bool hasLeftBottomCorner:  root.leftCornerStyle === "bottom"
        readonly property bool hasRightBottomCorner: root.rightCornerStyle === "bottom"
        readonly property bool hasLeftTopCorner:     root.leftCornerStyle === "top"
        readonly property bool hasRightTopCorner:    root.rightCornerStyle === "top"

        readonly property real dh: isExpanded ? overlayHeight : 0
        readonly property real totalY: Theme.moduleHeight + dh
        readonly property real radiusDh: isExpanded
            ? (root.lockInverseRadiusWhenOpen ? Math.max(0, _headerPill.y + root._radiusStage2Height - Theme.moduleHeight) : dh)
            : 0
        readonly property real radiusTotalY: Theme.moduleHeight + radiusDh
        readonly property real ox: (isExpanded && dh > 0.1) ? (root.leftCornerStyle === "side" ? Math.min(0, _overlay.x) : _overlay.x) : 0
        readonly property real rWallX: (isExpanded && dh > 0.1) ? (root.rightCornerStyle === "side" ? Math.max(root.width, _overlay.x + _overlay.width) : (_overlay.x + _overlay.width)) : root.width

        readonly property real _winWidth: (root.Window.window && root.Window.window.width > 0) ? root.Window.window.width : 0
        readonly property real _distToLeftEdge:  (isExpanded && _winWidth > 0) ? Math.max(0, root._globalX + ox) : 9999
        readonly property real _distToRightEdge: (isExpanded && _winWidth > 0) ? Math.max(0, _winWidth - (root._globalX + rWallX)) : 9999
        readonly property bool _dynamicLeftBottom:  !hasLeftBottomCorner  && root.dropdownAlignment === "screenLeft"  && isExpanded && dh > 0.1
        readonly property bool _dynamicRightBottom: !hasRightBottomCorner && root.dropdownAlignment === "screenRight" && isExpanded && dh > 0.1
        readonly property bool dynamicLeftBottomActive:  _dynamicLeftBottom  && root.bodyExpanded && _distToLeftEdge  <= 0.5
        readonly property bool dynamicRightBottomActive: _dynamicRightBottom && root.bodyExpanded && _distToRightEdge <= 0.5
        property real _dynamicLeftBottomProgress: -1.0
        property real _dynamicRightBottomProgress: -1.0
        readonly property real _dynamicLeftBottomBlend:  Math.max(0, _dynamicLeftBottomProgress)
        readonly property real _dynamicRightBottomBlend: Math.max(0, _dynamicRightBottomProgress)

        NumberAnimation {
            id: _leftBottomBlendAnim
            target: _flowingBg
            property: "_dynamicLeftBottomProgress"
            from: -1.0
            to: 1.0
            duration: Theme.verticalDuration / 2
            easing.type: Easing.InOutCubic
        }

        NumberAnimation {
            id: _rightBottomBlendAnim
            target: _flowingBg
            property: "_dynamicRightBottomProgress"
            from: -1.0
            to: 1.0
            duration: Theme.verticalDuration / 2
            easing.type: Easing.InOutCubic
        }

        onDynamicLeftBottomActiveChanged: {
            _leftBottomBlendAnim.stop()
            if (dynamicLeftBottomActive) _leftBottomBlendAnim.start()
            else _dynamicLeftBottomProgress = -1.0
        }

        onDynamicRightBottomActiveChanged: {
            _rightBottomBlendAnim.stop()
            if (dynamicRightBottomActive) _rightBottomBlendAnim.start()
            else _dynamicRightBottomProgress = -1.0
        }

        // Ramp horizontal arm smoothly from 0 to R when dh < 2R.
        readonly property real desiredSideRadiusX: (isExpanded && dh > 0.1)
            ? Math.min(Theme.inverseRadiusBase(radiusDh, root.inverseCornerSize), dh / 2)
            : 0

        readonly property real leftSideRadiusX: {
            if (!hasLeftSideCorner) return 0
            var r = desiredSideRadiusX
            if (root.parent && root.parent.isBarRow && root.dropdownAlignment !== "screenLeft") {
                r = Math.min(r, Math.max(0, (root.x + ox) - Theme.moduleEdgeRadius))
            }
            return r
        }

        readonly property real rightSideRadiusX: {
            if (!hasRightSideCorner) return 0
            var r = desiredSideRadiusX
            if (root.parent && root.parent.isBarRow && root.dropdownAlignment !== "screenRight") {
                r = Math.min(r, Math.max(0, (root.parent.width - Theme.moduleEdgeRadius) - (root.x + rWallX)))
            }
            return r
        }

        readonly property real leftTopRadiusX: hasLeftTopCorner ? Theme.inverseRadiusBase(radiusTotalY, root.topCornerRadius) : 0
        readonly property real rightTopRadiusX: hasRightTopCorner ? Theme.inverseRadiusBase(radiusTotalY, root.topCornerRadius) : 0

        // Keep bottom bezel corners at R x R while collapsed so they do not overlap neighbors.
        readonly property real _bottomCornerBlend: isExpanded ? root.contentOpacity : 0
        readonly property real leftBottomRadiusY: hasLeftBottomCorner
            ? (root.inverseCornerSize + (Theme.inverseRadiusBase(rWallX - ox, root.inverseCornerSize) - root.inverseCornerSize) * _bottomCornerBlend)
            : (_dynamicLeftBottom ? Theme.inverseRadiusBase(rWallX - ox, root.inverseCornerSize) * _dynamicLeftBottomBlend : 0)
        readonly property real rightBottomRadiusY: hasRightBottomCorner
            ? (root.inverseCornerSize + (Theme.inverseRadiusBase(rWallX - ox, root.inverseCornerSize) - root.inverseCornerSize) * _bottomCornerBlend)
            : (_dynamicRightBottom ? Theme.inverseRadiusBase(rWallX - ox, root.inverseCornerSize) * _dynamicRightBottomBlend : 0)

        readonly property real minX: {
            var v = Math.min(
                0,
                ox,
                hasLeftTopCorner ? -leftTopRadiusX : 0,
                hasLeftSideCorner ? (ox - leftSideRadiusX) : 0
            )
            return (isExpanded && _winWidth > 0) ? Math.max(-root._globalX, v) : v
        }
        readonly property real maxX: {
            var v = Math.max(
                root.width,
                rWallX,
                hasRightTopCorner ? (root.width + rightTopRadiusX) : root.width,
                hasRightSideCorner ? (rWallX + rightSideRadiusX) : root.width
            )
            return (isExpanded && _winWidth > 0) ? Math.min(_winWidth - root._globalX, v) : v
        }
        readonly property real maxY: totalY + Math.max(leftBottomRadiusY, rightBottomRadiusY)

        x: minX
        y: 0
        width: Math.max(1, maxX - minX)
        height: Math.max(Theme.moduleHeight, maxY)

        readonly property string pathData: {
            var R = root.inverseCornerSize
            var hw = root.width
            var hh = Theme.moduleHeight
            var dh = _flowingBg.dh
            var totalY = _flowingBg.totalY
            var radiusDh = _flowingBg.radiusDh
            var radiusTotalY = _flowingBg.radiusTotalY
            var ox = _flowingBg.ox
            var rWallX = _flowingBg.rWallX

            var topL = hasLeftTopCorner ? 0 : root.topLeftRadius
            var topR = hasRightTopCorner ? 0 : root.topRightRadius

            var cBotL = root.collapsedBottomLeftRadius
            var cBotR = root.collapsedBottomRightRadius
            var eBotL = (root.touchesPhysicalLeftEdge && hasLeftBottomCorner) ? 0 : root.expandedBottomLeftRadius
            var eBotR = (root.touchesPhysicalRightEdge && hasRightBottomCorner) ? 0 : root.expandedBottomRightRadius

            function calcBot(cR, eR) {
                if (!isExpanded || dh <= 0.1) return cR
                var stage1Target = (eR >= cR) ? Math.min(eR, Math.max(cR, R)) : Math.max(eR, Math.min(cR, R))
                var s1 = (stage1Target >= cR) ? Math.min(stage1Target, cR + dh / 2) : Math.max(stage1Target, cR - dh / 2)
                return s1 + (eR - s1) * root.contentOpacity
            }

            var botL = calcBot(cBotL, eBotL)
            var botR = calcBot(cBotR, eBotR)
            if (_dynamicLeftBottom)  botL *= Math.max(0, -_dynamicLeftBottomProgress)
            if (_dynamicRightBottom) botR *= Math.max(0, -_dynamicRightBottomProgress)

            var minSideV = Math.min(R, dh / 2)
            if (hasLeftSideCorner)  botL = Math.min(botL, Math.max(0, dh - minSideV))
            if (hasRightSideCorner) botR = Math.min(botR, Math.max(0, dh - minSideV))
            if (hasLeftTopCorner)   botL = Math.min(botL, Math.max(0, totalY - root.topCornerRadius))
            if (hasRightTopCorner)  botR = Math.min(botR, Math.max(0, totalY - root.topCornerRadius))

            var ik = Theme.bezierCircleK

            function sideCorner(active, baseArm, sideLen, maxSide, minR) {
                if (!active || baseArm <= 0.1) return null
                var longArm = Theme.inverseRadiusSide(sideLen, maxSide, minR)
                if (longArm <= 0.1) return null
                return {
                    b: baseArm,
                    s: longArm,
                    cS: Theme.inverseRadiusSmoothTolerance(longArm, minR),
                    cB: Theme.inverseRadiusBaseTolerance(baseArm, longArm)
                }
            }

            function bottomCorner(active, baseArm, sideLen, avail, minR, dynamicBlend) {
                if (!active) return null
                var target = Theme.inverseRadiusSide(sideLen, avail, minR)
                var longArm = dynamicBlend !== undefined
                    ? Math.min(avail, target * dynamicBlend)
                    : Math.min(avail, minR + (target - minR) * _bottomCornerBlend)
                var effMinR = dynamicBlend !== undefined ? Math.min(minR, longArm) : minR
                if (baseArm <= 0.1 || longArm <= 0.1) return null
                return {
                    b: baseArm,
                    s: longArm,
                    cS: Theme.inverseRadiusSmoothTolerance(longArm, effMinR),
                    cB: Theme.inverseRadiusBaseTolerance(baseArm, longArm)
                }
            }

            var lt = sideCorner(hasLeftTopCorner,   leftTopRadiusX,   radiusTotalY, totalY - botL, root.topCornerRadius)
            var rt = sideCorner(hasRightTopCorner,  rightTopRadiusX,  radiusTotalY, totalY - botR, root.topCornerRadius)
            var ls = sideCorner(hasLeftSideCorner,  leftSideRadiusX,  radiusDh,     dh - botL,     R)
            var rs = sideCorner(hasRightSideCorner, rightSideRadiusX, radiusDh,     dh - botR,     R)
            var lb = hasLeftBottomCorner
                ? bottomCorner(true, leftBottomRadiusY, rWallX - ox, Math.max(0, rWallX - ox - botR), R)
                : bottomCorner(_dynamicLeftBottom && _dynamicLeftBottomBlend > 0.01, leftBottomRadiusY, rWallX - ox, Math.max(0, rWallX - ox - botR), R, _dynamicLeftBottomBlend)
            var rb = hasRightBottomCorner
                ? bottomCorner(true, rightBottomRadiusY, rWallX - ox, Math.max(0, rWallX - ox - botL), R)
                : bottomCorner(_dynamicRightBottom && _dynamicRightBottomBlend > 0.01, rightBottomRadiusY, rWallX - ox, Math.max(0, rWallX - ox - botL), R, _dynamicRightBottomBlend)

            function f(v) { return Number(v).toFixed(2) }

            var p = ""

            if (lt) {
                p += "M " + f(-lt.b) + " 0 "
            } else if (topL > 0.1) {
                p += "M 0 " + f(topL) + " C 0 " + f(topL * ik) + ", " + f(topL * ik) + " 0, " + f(topL) + " 0 "
            } else {
                p += "M 0 0 "
            }

            if (rt) {
                p += "L " + f(hw + rt.b) + " 0 C " + f(hw + rt.b * rt.cB) + " 0, " + f(hw) + " " + f(rt.s * rt.cS) + ", " + f(hw) + " " + f(rt.s) + " "
            } else if (topR > 0.1) {
                p += "L " + f(hw - topR) + " 0 C " + f(hw - topR * ik) + " 0, " + f(hw) + " " + f(topR * ik) + ", " + f(hw) + " " + f(topR) + " "
            } else {
                p += "L " + f(hw) + " 0 "
            }

            if (rs) {
                p += "L " + f(hw) + " " + f(hh) + " L " + f(rWallX + rs.b) + " " + f(hh) + " "
                p += "C " + f(rWallX + rs.b * rs.cB) + " " + f(hh) + ", " + f(rWallX) + " " + f(hh + rs.s * rs.cS) + ", " + f(rWallX) + " " + f(hh + rs.s) + " "
                p += "L " + f(rWallX) + " " + f(totalY - botR) + " "
            } else if (hasRightSideCorner || (isExpanded && dh > 0.1 && rWallX > hw + 0.1)) {
                p += "L " + f(hw) + " " + f(hh) + " L " + f(rWallX) + " " + f(hh) + " L " + f(rWallX) + " " + f(totalY - botR) + " "
            } else if (hasRightBottomCorner) {
                p += "L " + f(hw) + " " + f(totalY) + " "
            } else {
                p += "L " + f(hw) + " " + f(totalY - botR) + " "
            }

            if (rb) {
                p += "L " + f(rWallX) + " " + f(totalY + rb.b) + " C " + f(rWallX) + " " + f(totalY + rb.b * rb.cB) + ", " + f(rWallX - rb.s * rb.cS) + " " + f(totalY) + ", " + f(rWallX - rb.s) + " " + f(totalY) + " "
            } else if (botR > 0.1) {
                p += "C " + f(rWallX) + " " + f(totalY - botR * ik) + ", " + f(rWallX - botR * ik) + " " + f(totalY) + ", " + f(rWallX - botR) + " " + f(totalY) + " "
            } else {
                p += "L " + f(rWallX) + " " + f(totalY) + " "
            }

            var lBotCornerX = lb ? (ox + lb.s) : (ox + botL)
            p += "L " + f(lBotCornerX) + " " + f(totalY) + " "

            if (lb) {
                p += "C " + f(ox + lb.s * lb.cS) + " " + f(totalY) + ", " + f(ox) + " " + f(totalY + lb.b * lb.cB) + ", " + f(ox) + " " + f(totalY + lb.b) + " L " + f(ox) + " " + f(totalY) + " "
            } else if (botL > 0.1) {
                p += "C " + f(ox + botL * ik) + " " + f(totalY) + ", " + f(ox) + " " + f(totalY - botL * ik) + ", " + f(ox) + " " + f(totalY - botL) + " "
            } else {
                p += "L " + f(ox) + " " + f(totalY) + " "
            }

            if (lt) {
                p += "L 0 " + f(lt.s) + " C 0 " + f(lt.s * lt.cS) + ", " + f(-lt.b * lt.cB) + " 0, " + f(-lt.b) + " 0 "
            } else if (ls) {
                p += "L " + f(ox) + " " + f(hh + ls.s) + " C " + f(ox) + " " + f(hh + ls.s * ls.cS) + ", " + f(ox - ls.b * ls.cB) + " " + f(hh) + ", " + f(ox - ls.b) + " " + f(hh) + " "
                p += "L 0 " + f(hh) + " L 0 " + f(topL) + " "
            } else if (hasLeftSideCorner || (isExpanded && dh > 0.1 && ox < -0.1)) {
                p += "L " + f(ox) + " " + f(hh) + " L 0 " + f(hh) + " L 0 " + f(topL) + " "
            } else {
                p += "L 0 " + f(topL) + " "
            }

            return p + "Z"
        }

        Shape {
            visible: root.renderBackgroundLocally
            x: -_flowingBg.minX
            y: 0
            antialiasing: true
            smooth: true
            asynchronous: false
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: _flowingBg.animatedColor
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: _flowingBg.pathData }
            }
        }

        HoverHandler { id: _flowingBgHover }
    }

    property bool collapseOnHoverExit: true
    property bool extraHovered: false

    readonly property bool rawHovered: root.hovered || _overlayHover.hovered || _flowingBgHover.hovered
                                    || _headerPillHover.hovered
                                    || (_barTabMouseArea.containsMouse && (root.expanded || root.pillDropped))
                                    || _expandedLabel.hovered || extraHovered
    property bool isHovered: rawHovered || _hoverGraceTimer.running

    Timer {
        id: _hoverGraceTimer
        interval: 120
    }

    onRawHoveredChanged: {
        if (!rawHovered && expanded) {
            _hoverGraceTimer.restart()
        } else if (rawHovered) {
            _hoverGraceTimer.stop()
        }
    }

    onIsHoveredChanged: {
        if (!isHovered && expanded && collapseOnHoverExit) {
            root.expanded = false
        }
    }

    onCollapseOnHoverExitChanged: {
        if (collapseOnHoverExit && !isHovered && expanded) {
            root.expanded = false
        }
    }

    function collapseModule() {
        root.expanded = false
    }

    onLockInverseRadiusWhenOpenChanged: {
        _lockedExpandedHeight = (lockInverseRadiusWhenOpen && bodyExpanded) ? expandedHeight : -1
    }

    onBodyExpandedChanged: {
        if (bodyExpanded && lockInverseRadiusWhenOpen && _lockedExpandedHeight < 0) {
            _lockedExpandedHeight = expandedHeight
        }
    }

    onContentVisibleChanged: {
        if (!contentVisible) {
            _lockedExpandedHeight = -1
        }
    }

    function _setPillDropped(dropped) {
        if (root.pillDropped === dropped) return
        _headerPillYAnim.duration = dropped ? Math.round(Theme.verticalDuration * 0.6) : Theme.verticalDuration
        _headerPillYAnim.easing.type = dropped ? root.expandEasingType : root.collapseEasingType
        root.pillDropped = dropped
    }

    Timer {
        id: _stageOverlapTimer
        interval: Math.round(Theme.verticalDuration / 5)
        repeat: false
        onTriggered: {
            if (root.expanded) {
                root.bodyExpanded = true
            } else {
                root._setPillDropped(false)
            }
        }
    }

    function _checkStage2CollapseDone() {
        if (!root.expanded && !root.bodyExpanded && root.pillDropped) {
            if (!_heightAnim.running && !_overlayWidthAnim.running && !_widthAnim.running) {
                _stageOverlapTimer.stop()
                root._setPillDropped(false)
            }
        }
    }

    onExpandedChanged: {
        if (expanded) {
            SharedState.setActiveModule(root)
            root._setPillDropped(true)
            if (!_headerPillYAnim.running && Math.abs(_headerPill.y - Theme.moduleHeight) < 0.5) {
                _stageOverlapTimer.stop()
                root.bodyExpanded = true
            } else {
                _stageOverlapTimer.restart()
            }
        } else {
            root._wheelScrollDelta = 0
            _wheelScrollResetTimer.stop()
            SharedState.clearActiveModule(root)
            if (!root.bodyExpanded && !_heightAnim.running && !_overlayWidthAnim.running && !_widthAnim.running) {
                _stageOverlapTimer.stop()
                root._setPillDropped(false)
            } else {
                root.bodyExpanded = false
                _stageOverlapTimer.restart()
                Qt.callLater(root._checkStage2CollapseDone)
            }
        }
    }

    property int expandEasingType: Easing.OutQuint
    property int collapseEasingType: Easing.OutQuint

    Behavior on _stage2Height {
        NumberAnimation {
            id: _heightAnim
            duration: Theme.verticalDuration
            easing.type: root.bodyExpanded ? root.expandEasingType : root.collapseEasingType
            onRunningChanged: if (!running) root._checkStage2CollapseDone()
        }
    }

    Behavior on _radiusStage2Height {
        enabled: root.lockInverseRadiusWhenOpen
        NumberAnimation {
            id: _radiusHeightAnim
            duration: Theme.verticalDuration
            easing.type: root.bodyExpanded ? root.expandEasingType : root.collapseEasingType
        }
    }

    Behavior on implicitWidth {
        NumberAnimation {
            id: _widthAnim
            duration: Theme.horizontalDuration
            easing.type: Easing.OutBack
            onRunningChanged: if (!running) root._checkStage2CollapseDone()
        }
    }

    property real contentOpacity: bodyExpanded ? 1.0 : 0.0
    Behavior on contentOpacity {
        NumberAnimation {
            id: _opacityAnim
            duration: root.bodyExpanded ? Theme.verticalDuration : Math.round(Theme.verticalDuration * 0.4)
            easing.type: root.bodyExpanded ? root.expandEasingType : Easing.OutCubic
        }
    }

    readonly property bool contentVisible: expanded || pillDropped || bodyExpanded
                                        || _heightAnim.running || _radiusHeightAnim.running
                                        || _overlayWidthAnim.running
                                        || _opacityAnim.running || _headerPillYAnim.running
                                        || contentOpacity > 0.01 || _headerPill.y > 0.5

    property alias overlay: _overlay
    property alias dropdownLayout: _dropdownColumn
    property alias dropdownContent: _dropdownColumn.data
    property Component dropdownComponent: null

    property real expandedDropdownWidth: cardWidth > 0 ? (cardWidth + Theme.dropdownMargin * 2) : root.implicitWidth
    property string dropdownAlignment: "right"

    Item {
        id: _overlay
        z: 2
        y: _headerPill.y
        width: root.bodyExpanded ? root.expandedDropdownWidth : root.collapsedWidth
        height: root._stage2Height
        clip: true

        x: {
            var rw = root.width
            var w = width
            var align = root.dropdownAlignment
            var gx = root._globalX
            var win = root.Window.window
            var winWidth = (win && win.width > 0) ? win.width : Screen.width

            if (align === "screenLeft" || align === "screenRight") {
                if (!root.contentVisible || winWidth <= 0) return (rw - w) / 2
                var wC = root.collapsedWidth
                var wE = root.expandedDropdownWidth
                var t = wE > wC ? Math.max(0, Math.min(1, (w - wC) / (wE - wC))) : root.contentOpacity
                var startX = (rw - wC) / 2
                var targetX = align === "screenLeft"
                    ? -gx
                    : Math.max(root.leftEdgeGap - gx, winWidth - gx - wE)
                return startX + t * (targetX - startX)
            }

            // Resolve placement against final target width so the overlay does not slide mid-animation.
            var wT = (root.expanded || root.bodyExpanded || root.pillDropped) ? root.expandedDropdownWidth : w

            function pref(ww) {
                if (align === "left") return 0
                if (align === "center") return (rw - ww) / 2
                if (align === "right") return rw - ww
                return (winWidth > 0 && gx < winWidth / 2) ? 0 : (rw - ww)
            }

            if (root.rightCornerStyle === "top" && align === "right") return rw - w
            if (root.leftCornerStyle === "top" && align === "left") return 0

            var prefX = pref(w)
            if (winWidth > 0) {
                var minX = root.leftEdgeGap - gx
                var maxXT = winWidth - root.rightEdgeGap - gx - wT
                if (minX <= maxXT) {
                    var finalX = Math.max(minX, Math.min(pref(wT), maxXT))
                    var wC = root.collapsedWidth
                    var t = wT > wC ? Math.max(0, Math.min(1, (w - wC) / (wT - wC))) : 1
                    var maxX = winWidth - root.rightEdgeGap - gx - w
                    return Math.max(minX, Math.min(prefX + t * (finalX - pref(wT)), maxX))
                }
            }
            return prefX
        }

        Behavior on width {
            NumberAnimation {
                id: _overlayWidthAnim
                duration: Theme.horizontalDuration
                easing.type: root.bodyExpanded ? root.expandEasingType : root.collapseEasingType
                onRunningChanged: if (!running) root._checkStage2CollapseDone()
            }
        }

        MouseArea {
            id: _overlayWheelArea
            z: -1
            anchors {
                top: parent.top
                topMargin: root.titleBarHeight
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            visible: root.wheelScrollEnabled && root.contentVisible
            enabled: root.wheelScrollEnabled && root.bodyExpanded
            acceptedButtons: Qt.NoButton
            onWheel: (wheel) => root._handleWheelScroll(wheel)
        }

        ColumnLayout {
            id: _dropdownColumn
            visible: root._hasDropdownItems && root.contentVisible
            opacity: root.contentOpacity
            width: root.cardWidth > 0 ? root.cardWidth : implicitWidth
            spacing: Theme.cardMargin
            anchors {
                top: parent.top
                topMargin: root.titleBarHeight
                horizontalCenter: parent.horizontalCenter
            }

            Loader {
                id: _dropdownLoader
                active: root.dropdownComponent !== null && root.contentVisible
                visible: active
                sourceComponent: root.dropdownComponent
                Layout.fillWidth: true
            }

            scale: root.bodyExpanded ? 1 : 0
            transformOrigin: Item.Top
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.verticalDuration
                    easing.type: root.bodyExpanded ? root.expandEasingType : root.collapseEasingType
                }
            }
        }

        HoverHandler { id: _overlayHover }
    }

    property bool useDefaultPill: true

    signal pillWheel(var wheel)
    signal pillRightClicked(var mouse)

    property bool wheelScrollEnabled: false
    property bool wheelScrollWhenCollapsed: false
    property int  wheelScrollThreshold: 120
    property int  _wheelScrollDelta: 0

    // direction: -1 = up/previous, +1 = down/next.
    signal wheelStep(int direction)

    Timer {
        id: _wheelScrollResetTimer
        interval: 350
        onTriggered: root._wheelScrollDelta = 0
    }

    function _handleWheelScroll(wheel) {
        if (!root.wheelScrollEnabled) return
        _wheelScrollResetTimer.restart()

        var dy = (wheel && wheel.angleDelta) ? wheel.angleDelta.y : 0
        var dx = (wheel && wheel.angleDelta) ? wheel.angleDelta.x : 0
        var delta = Math.abs(dy) >= Math.abs(dx) ? dy : -dx
        if (delta === 0) return

        if ((root._wheelScrollDelta > 0 && delta < 0)
            || (root._wheelScrollDelta < 0 && delta > 0)) {
            root._wheelScrollDelta = 0
        }

        root._wheelScrollDelta += delta

        if (root._wheelScrollDelta >= root.wheelScrollThreshold) {
            root._wheelScrollDelta = 0
            root.wheelStep(-1)
        } else if (root._wheelScrollDelta <= -root.wheelScrollThreshold) {
            root._wheelScrollDelta = 0
            root.wheelStep(1)
        }

        if (wheel && wheel.accepted !== undefined) {
            wheel.accepted = true
        }
    }

    property string pillText: ""
    property real   pillPercent: 0
    property string pillVariant: "neutral"
    property real   pillColorOpacity: Theme.moduleOpacity
    property var    pillBorderColor: null
    property int    pillBorderWidth: 0
    property var    pillFillColor: null
    property string expandedPillLabel: ""
    property int    expandedLabelPixelSize: Theme.fontSize + 5
    property string pillBgImageSource: ""
    property real   pillBgImageOpacity: 0.35
    property real   pillBgImageBrightness: 0.35
    property real   pillBgImageContrast: 0.0
    property real   pillBgImageDarkOverlayOpacity: 0.0

    MouseArea {
        id: _barTabMouseArea
        z: 3
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Theme.moduleHeight
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        enabled: (root.expanded || root.pillDropped) && root.showCloseButton
        clip: true

        readonly property real closeProgress: root.showCloseButton
            ? Math.max(0.0, Math.min(1.0, _headerPill.y / Theme.moduleHeight))
            : 0.0

        visible: root.showCloseButton && (root.expanded || root.pillDropped || _closeButtonContainer.y > -_closeButtonContainer.height + 0.1)

        onClicked: root.collapseModule()
        onWheel: (wheel) => {
            root.pillWheel(wheel)
            if (root.wheelScrollEnabled && (root.expanded || root.wheelScrollWhenCollapsed)) {
                root._handleWheelScroll(wheel)
            }
        }

        property color buttonColor: Qt.rgba(
            Theme.palettePaper.r,
            Theme.palettePaper.g,
            Theme.palettePaper.b,
            pressed ? 0.08 : (containsMouse ? 0.18 : 0.10)
        )

        Behavior on buttonColor {
            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Item {
            id: _closeButtonContainer
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.closeButtonWidth
            height: root.closeButtonHeight
            y: (_barTabMouseArea.closeProgress - 1.0) * height

            Shape {
                id: _closeButtonShape
                anchors.fill: parent
                visible: width > 0.1 && height > 0.1
                antialiasing: true
                smooth: true
                asynchronous: false
                preferredRendererType: Shape.CurveRenderer

                readonly property real invR: Math.max(0, Math.min(root.closeButtonInverseRadius, height, width / 2))
                readonly property real bodyW: Math.max(0, width - 2 * invR)
                readonly property real botR: Math.max(0, Math.min(root.closeButtonRadius, height - invR, bodyW / 2))
                readonly property real leftX: invR
                readonly property real rightX: width - invR
                readonly property real botY: bodyW > 0.1 ? height : invR

                ShapePath {
                    fillColor: _barTabMouseArea.buttonColor
                    strokeColor: "transparent"
                    strokeWidth: 0
                    startX: 0; startY: 0

                    PathLine { x: _closeButtonShape.width; y: 0 }
                    PathArc  { x: _closeButtonShape.rightX; y: _closeButtonShape.invR; radiusX: _closeButtonShape.invR; radiusY: _closeButtonShape.invR; direction: PathArc.Counterclockwise }
                    PathLine { x: _closeButtonShape.rightX; y: _closeButtonShape.botY - _closeButtonShape.botR }
                    PathArc  { x: _closeButtonShape.rightX - _closeButtonShape.botR; y: _closeButtonShape.botY; radiusX: _closeButtonShape.botR; radiusY: _closeButtonShape.botR }
                    PathLine { x: _closeButtonShape.leftX + _closeButtonShape.botR; y: _closeButtonShape.botY }
                    PathArc  { x: _closeButtonShape.leftX; y: _closeButtonShape.botY - _closeButtonShape.botR; radiusX: _closeButtonShape.botR; radiusY: _closeButtonShape.botR }
                    PathLine { x: _closeButtonShape.leftX; y: _closeButtonShape.invR }
                    PathArc  { x: 0; y: 0; radiusX: _closeButtonShape.invR; radiusY: _closeButtonShape.invR; direction: PathArc.Counterclockwise }
                }
            }

            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: _barTabMouseArea.pressed ? 1 : (_barTabMouseArea.containsMouse ? -2 : 0)
                text: root.closeButtonText
                color: Qt.rgba(
                    Theme.textPrimary.r,
                    Theme.textPrimary.g,
                    Theme.textPrimary.b,
                    _barTabMouseArea.pressed ? 0.90 : (_barTabMouseArea.containsMouse ? 1.0 : 0.70)
                )
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true

                Behavior on anchors.verticalCenterOffset {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    property alias headerPill: _headerPill
    property alias pillContent: _headerPill.pillContent

    PillBarButton {
        id: _headerPill
        visible: root.useDefaultPill
        z: 1

        variant: "transparent"
        color: "transparent"
        colorOpacity: 0.5

        pillText:    root.pillText
        percent:     root.pillPercent
        pillVariant: root.pillVariant
        pillColorOpacity: root.pillColorOpacity
        pillBorderColor: root.pillBorderColor
        pillBorderWidth: root.pillBorderWidth
        pillFillColor: root.pillFillColor
        bgImageSource: root.pillBgImageSource
        bgImageOpacity: root.pillBgImageOpacity
        bgImageBrightness: root.pillBgImageBrightness
        bgImageContrast: root.pillBgImageContrast
        bgImageDarkOverlayOpacity: root.pillBgImageDarkOverlayOpacity

        pillTopLeftRadius:  root.bodyExpanded ? Theme.pillCollapsedRadius + 10 : Theme.pillCollapsedRadius
        pillTopRightRadius: root.bodyExpanded ? Theme.pillCollapsedRadius + 10 : Theme.pillCollapsedRadius

        noHoverColorChange: true
        noPressColorChange: true
        hasScaleAnimation: !root.expanded && !root.pillDropped

        hovered: _headerPillHover.hovered || root.hovered

        x: root.contentVisible ? _overlay.x : 0
        y: root.pillDropped ? Theme.moduleHeight : 0
        width: root.contentVisible ? _overlay.width : root.width
        height: root._stage2Height
        implicitWidth: root.implicitWidth
        expanded: root.bodyExpanded
        pillPaddingH: root.bodyExpanded ? Theme.pillExpandedPaddingH : Theme.pillCollapsedPaddingH
        pillRadius: root.bodyExpanded ? root.expandedPillRadius : root.collapsedPillRadius

        Behavior on y {
            NumberAnimation {
                id: _headerPillYAnim
                duration: Theme.verticalDuration
                easing.type: root.expandEasingType
                onRunningChanged: {
                    if (!running && root.expanded && root.pillDropped && !root.bodyExpanded) {
                        _stageOverlapTimer.stop()
                        root.bodyExpanded = true
                    }
                }
            }
        }

        HoverHandler { id: _headerPillHover }

        MouseArea {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: root.bodyExpanded ? root.titleBarHeight : parent.height
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPressedChanged: {
                var isPressed = pressed && (pressedButtons & Qt.LeftButton)
                root.pressed = isPressed
                _headerPill.pressed = isPressed
            }
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    root.pillRightClicked(mouse)
                } else {
                    root.expanded = !root.expanded
                }
            }
            onWheel: (wheel) => {
                root.pillWheel(wheel)
                if (root.wheelScrollEnabled && (root.expanded || root.wheelScrollWhenCollapsed)) {
                    root._handleWheelScroll(wheel)
                }
            }
        }

        HoverMarqueeText {
            id: _expandedLabel
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            height: root.titleBarHeight
            text: root.expandedPillLabel
            textColor: Theme.textPrimary
            fontFamily: Theme.font
            pixelSize: root.expandedLabelPixelSize
            fontBold: true
            textMaxWidth: Math.max(100, parent.width - 40)
            horizontalAlignment: Text.AlignHCenter
            visible: opacity > 0 && root.expandedPillLabel !== ""
            opacity: root.bodyExpanded ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.verticalDuration
                    easing.type: root.bodyExpanded ? root.expandEasingType : root.collapseEasingType
                }
            }
        }
    }
}
