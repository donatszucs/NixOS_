import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import QtQuick.Effects

import "../elements"
import "../services"

ExpandableModule {
    id: nowPlayingModule
    property string screenName: ""
    collapsedBottomRightRadius: Theme.moduleEdgeRadius
    extraHovered: collapsedRowHover.hovered || collapsedTitleText.hovered

    readonly property string titleText: SystemServices.titleText
    readonly property string authorText: SystemServices.authorText
    readonly property string albumText: SystemServices.albumText
    readonly property string playPauseIcon: SystemServices.playPauseIcon
    property string defaultPlayerIcon: "󰎆"
    property string defaultPlayerIconSource: ""

    readonly property bool hasPlayer: SystemServices.hasPlayer
    // Retained for ExpandableModule and Bar compatibility.
    readonly property bool isPlaying: hasPlayer

    readonly property bool isMediaPlaying: SystemServices.isMediaPlaying
    readonly property bool isNothingPlaying: !hasPlayer || titleText === "Nothing playing"
    readonly property bool showPlayerIcon: expanded || !isNothingPlaying

    onHasPlayerChanged: {
        if (!hasPlayer && nowPlayingModule.expanded) {
            nowPlayingModule.expanded = false
        }
    }

    onExpandedChanged: {
        if (expanded && !hasPlayer) {
            expanded = false
        }
    }

    property bool _expandedRegistered: false
    onBodyExpandedChanged: {
        if (bodyExpanded && !_expandedRegistered) {
            _expandedRegistered = true
            SystemServices.registerNowPlayingExpanded()
        } else if (!bodyExpanded && _expandedRegistered) {
            _expandedRegistered = false
            SystemServices.unregisterNowPlayingExpanded()
        }
    }
    Component.onDestruction: {
        if (_expandedRegistered) {
            _expandedRegistered = false
            SystemServices.unregisterNowPlayingExpanded()
        }
    }

    readonly property var currentPlayer: SystemServices.currentPlayer
    readonly property int playerCount: SystemServices.playerCount
    readonly property var playersList: SystemServices.playersList

    readonly property real currentPosition: SystemServices.currentPosition
    readonly property real trackLength: SystemServices.trackLength
    readonly property bool scrubbing: SystemServices.scrubbing

    readonly property bool canPrev: SystemServices.canPrev
    readonly property bool canNext: SystemServices.canNext
    readonly property bool canSeek: SystemServices.canSeek

    readonly property bool showProgressBorder: !bodyExpanded && hasPlayer && trackLength > 0

    pillPercent: 0
    pillVariant: bodyExpanded ? "neutral" : "dark"
    pillColorOpacity: 1.0
    pillBgImageSource: currentPlayer && currentPlayer.trackArtUrl ? currentPlayer.trackArtUrl : ""
    pillBgImageBrightness: 0.3
    pillBgImageOpacity: 0.4

    cardWidth: 260
    readonly property real artStageWidth: cardWidth

    readonly property bool artReady: SystemServices.artReady
    readonly property real currentAspect: SystemServices.artAspect
    readonly property real targetThumbnailHeight: Math.max(90, Math.round(artStageWidth / currentAspect))
    readonly property real targetCardHeight: Theme.cardHeaderHeight + targetThumbnailHeight

    property real cardHeight: targetCardHeight
    Behavior on cardHeight {
        NumberAnimation {
            duration: Theme.verticalDuration
            easing.type: Easing.OutCubic
        }
    }
    readonly property real thumbnailHeight: cardHeight - Theme.cardHeaderHeight

    Text {
        id: collapsedTitleMeasure
        visible: false
        text: nowPlayingModule.titleText
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 1
        font.bold: true
    }

    readonly property real _collapsedNaturalRowWidth:
        (!isNothingPlaying ? (4 + 16 + 6) : 0)
        + Math.min(collapsedTitleMeasure.implicitWidth + 10, 150)

    expandedHeight: targetCardHeight + Theme.moduleHeight + nowPlayingModule.titleBarHeight + Theme.dropdownMargin
    naturalWidth: Math.max(70, Math.min(200, Math.round(_collapsedNaturalRowWidth + 26)))
    dropdownAlignment: "right"

    leftCornerStyle: "side"
    rightCornerStyle: "top"
    lockInverseRadiusWhenOpen: true

    onPillRightClicked: {
        nowPlayingModule.doTogglePlay()
    }

    wheelScrollEnabled: true
    wheelScrollWhenCollapsed: true
    onWheelStep: (direction) => SystemServices.stepPlayer(direction)

    function formatTime(seconds, forceHours, forceDays) {
        if (isNaN(seconds) || seconds === undefined || seconds === null || seconds < 0) {
            if (forceDays) return "0d 00:00:00"
            if (forceHours) return "0:00:00"
            return "0:00"
        }
        var totalSec = Math.floor(seconds)
        var years = Math.floor(totalSec / 31536000)
        var remSec = totalSec % 31536000
        var days = Math.floor(remSec / 86400)
        remSec = remSec % 86400
        var hours = Math.floor(remSec / 3600)
        var mins = Math.floor((remSec % 3600) / 60)
        var secs = remSec % 60

        var pad2 = function(n) { return (n < 10 ? "0" : "") + n }

        var prefix = ""
        if (years > 0) {
            prefix = years + "y " + days + "d "
        } else if (days > 0 || forceDays) {
            prefix = days + "d "
        }

        if (prefix !== "") {
            return prefix + pad2(hours) + ":" + pad2(mins) + ":" + pad2(secs)
        }

        if (hours > 0 || forceHours) {
            return hours + ":" + pad2(mins) + ":" + pad2(secs)
        }
        return mins + ":" + pad2(secs)
    }

    function getPlayerIconSource(player) {
        if (!player) return defaultPlayerIconSource

        var candidates = []

        if (player.desktopEntry) {
            candidates.push(player.desktopEntry)
            candidates.push(player.desktopEntry.toLowerCase())
        }

        if (player.identity) {
            var idLower = player.identity.toLowerCase()
            candidates.push(idLower)
            var firstWord = idLower.split(/\s+/)[0]
            if (firstWord !== idLower) candidates.push(firstWord)
        }

        if (player.dbusName) {
            var prefix = "org.mpris.MediaPlayer2."
            if (player.dbusName.indexOf(prefix) === 0) {
                var clean = player.dbusName.substring(prefix.length).split(".")[0].toLowerCase()
                candidates.push(clean)
            }
        }

        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i]
            if (c && Quickshell.hasThemeIcon(c)) {
                return Quickshell.iconPath(c)
            }
        }

        return ""
    }

    function getPlayerIcon(player) {
        if (!player) return ""
        return getPlayerIconSource(player) !== "" ? "" : defaultPlayerIcon
    }

    function getPlayerName(player) {
        if (!player) return ""
        var id = player.identity || player.desktopEntry || "Media"
        if (id.toLowerCase().indexOf("zen") !== -1) return "Zen"
        if (id.toLowerCase().indexOf("spotify") !== -1) return "Spotify"
        if (id.toLowerCase().indexOf("firefox") !== -1) return "Firefox"
        return id
    }

    function doTogglePlay() { SystemServices.doTogglePlay() }
    function doPrevious()   { SystemServices.doPrevious() }
    function doNext()       { SystemServices.doNext() }
    function doStop()       { SystemServices.doStop() }

    readonly property bool spotifySpecialActive: SystemServices.isSpecialActive("spotify")
    readonly property bool isSpotifyPlayer: {
        var p = nowPlayingModule.currentPlayer
        if (!p) return false
        var id = ((p.identity || "") + " " + (p.desktopEntry || "") + " " + (p.dbusName || "")).toLowerCase()
        return id.indexOf("spotify") !== -1
    }
    function toggleSpotify() { SystemServices.toggleSpecial("spotify", nowPlayingModule.screenName) }

    Component {
        id: artPlaceholder
        Rectangle {
            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.25)

            Text {
                anchors.centerIn: parent
                text: "󰎆"
                font.family: Theme.font
                font.pixelSize: 42
                color: Theme.palette("dark").text
                opacity: 0.35
            }
        }
    }


    pillContent: BorderProgressIndicator {
        id: collapsedProgressBorder
        anchors.fill: parent
        active: nowPlayingModule.showProgressBorder
        progress: nowPlayingModule.trackLength > 0
            ? Math.max(0.0, Math.min(1.0, nowPlayingModule.currentPosition / nowPlayingModule.trackLength))
            : 0.0
        animateProgress: true
        animationDuration: 350
        animationEasing: Easing.Linear
        accentColor: Theme.paletteAccent
        coreOpacity: 1.0
        glowOpacity: 0.38
        trimTrack: true
        trackColor: Theme.paletteInk
        trackWidth: 3.5
        trackOpacity: 0.55
        topLeftRadius: nowPlayingModule.headerPill.pill.topLeftRadius
        topRightRadius: nowPlayingModule.headerPill.pill.topRightRadius
        bottomLeftRadius: nowPlayingModule.headerPill.pill.bottomLeftRadius
        bottomRightRadius: nowPlayingModule.headerPill.pill.bottomRightRadius
    }

    RowLayout {
        id: collapsedRow
        parent: nowPlayingModule
        anchors.horizontalCenter: nowPlayingModule.headerPill.horizontalCenter
        anchors.verticalCenter: nowPlayingModule.headerPill.top
        anchors.verticalCenterOffset: nowPlayingModule.bodyExpanded
            ? Math.round(nowPlayingModule.titleBarHeight / 2)
            : Math.round(Theme.moduleHeight / 2)
        spacing: nowPlayingModule.bodyExpanded ? 8 : (nowPlayingModule.showPlayerIcon ? 6 : 0)
        z: 10
        transformOrigin: Item.Center
        scale: nowPlayingModule.headerPill.pillScale

        layer.enabled: !SharedState.vramSavingMode
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.85)
            shadowBlur: 0.6
            shadowVerticalOffset: 1
            shadowHorizontalOffset: 0
        }

        HoverHandler {
            id: collapsedRowHover
        }

        Behavior on anchors.verticalCenterOffset {
            NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
        }
        Behavior on spacing {
            NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
        }

        Item {
            id: collapsedIconItem
            visible: nowPlayingModule.showPlayerIcon
            implicitWidth: visible ? (nowPlayingModule.bodyExpanded ? 18 : 16) : 0
            implicitHeight: visible ? (nowPlayingModule.bodyExpanded ? 18 : 16) : 0
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: visible ? 4 : 0

            Behavior on implicitWidth {
                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
            }
            Behavior on implicitHeight {
                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
            }

            Image {
                id: collapsedAppIcon
                anchors.fill: parent
                sourceSize.width: 36
                sourceSize.height: 36
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: nowPlayingModule.getPlayerIconSource(nowPlayingModule.currentPlayer)
                visible: status === Image.Ready && source !== ""
            }

            Text {
                anchors.centerIn: parent
                text: nowPlayingModule.getPlayerIcon(nowPlayingModule.currentPlayer)
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: nowPlayingModule.bodyExpanded ? Theme.fontSize + 1 : Theme.fontSize
                visible: !collapsedAppIcon.visible
            }
        }

        HoverMarqueeText {
            id: collapsedTitleText
            clip: true
            Layout.alignment: Qt.AlignVCenter
            text: nowPlayingModule.titleText
            textMaxWidth: nowPlayingModule.bodyExpanded ? 210 : 150
            fontFamily: Theme.font
            pixelSize: nowPlayingModule.bodyExpanded ? Theme.fontSize : Theme.fontSize - 1
            textColor: Theme.textPrimary
            fontBold: true
            horizontalAlignment: nowPlayingModule.isNothingPlaying ? Text.AlignHCenter : Text.AlignLeft

            Behavior on textMaxWidth {
                NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
            }
        }
    }

    dropdownComponent: Component {
        ColumnLayout {
            spacing: Theme.cardMargin

            BaseCard {
            id: carouselPanel
            Layout.fillWidth: true
            implicitHeight: nowPlayingModule.cardHeight
            Layout.preferredHeight: nowPlayingModule.cardHeight
            hasHeader: true

                headerContent: [
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: nowPlayingModule.isSpotifyPlayer ? 8 : 12
                        spacing: 6

                        ModuleButton {
                            id: prevBtn
                            variant: "dark"
                            cursorShape: nowPlayingModule.canPrev ? Qt.PointingHandCursor : Qt.ArrowCursor
                            textFont: 17
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter
                            bottomLeftRadius: Theme.cardButtonRadius
                            topLeftRadius: Theme.cardButtonRadius
                            bottomRightRadius: 0
                            topRightRadius: 0

                            label: "󰙣"
                            textColor: nowPlayingModule.canPrev ? Theme.textPrimary : Theme.statusDisabled
                            opacity: nowPlayingModule.canPrev ? 1.0 : 0.45

                            onClicked: nowPlayingModule.doPrevious()
                        }

                        ModuleButton {
                            id: nextBtn
                            variant: "dark"
                            cursorShape: nowPlayingModule.canNext ? Qt.PointingHandCursor : Qt.ArrowCursor
                            textFont: 17
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter
                            Layout.leftMargin: -6
                            bottomRightRadius: Theme.cardButtonRadius
                            topRightRadius: Theme.cardButtonRadius
                            bottomLeftRadius: 0
                            topLeftRadius: 0

                            label: "󰙡"
                            textColor: nowPlayingModule.canNext ? Theme.textPrimary : Theme.statusDisabled
                            opacity: nowPlayingModule.canNext ? 1.0 : 0.45

                            onClicked: nowPlayingModule.doNext()
                        }

                        HoverMarqueeText {
                            id: scrollingAuthorText
                            clip: true
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter

                            text: {
                                var art = nowPlayingModule.authorText
                                var alb = nowPlayingModule.albumText
                                if (art && alb && art !== alb) return art + " — " + alb
                                if (art) return art
                                if (alb) return alb
                                return nowPlayingModule.getPlayerName(nowPlayingModule.currentPlayer)
                            }
                            textMaxWidth: Math.max(40, nowPlayingModule.cardWidth - (nowPlayingModule.isSpotifyPlayer ? 118 : 86))
                            fontFamily: Theme.font
                            pixelSize: Theme.fontSize - 1
                            textColor: Theme.textPrimary
                            opacity: 0.9
                            fontBold: false
                        }

                        ModuleButton {
                            id: spotifyBtn
                            variant: nowPlayingModule.spotifySpecialActive ? "light" : "dark"
                            visible: nowPlayingModule.isSpotifyPlayer
                            cursorShape: Qt.PointingHandCursor
                            textFont: 16
                            Layout.minimumWidth: 30
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter
                            radius: Theme.cardButtonRadius

                            label: ""

                            onClicked: nowPlayingModule.toggleSpotify()
                        }
                    }
                ]

                Item {
                    id: artStage
                    anchors.top: carouselPanel.headerBar.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    clip: true
                    z: 10

                    ListView {
                        id: playerCarousel
                        anchors.fill: parent
                        model: nowPlayingModule.playersList
                        orientation: ListView.Horizontal
                        interactive: false
                        boundsBehavior: Flickable.StopAtBounds
                        preferredHighlightBegin: 0
                        preferredHighlightEnd: width
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        snapMode: ListView.SnapOneItem
                        highlightMoveDuration: Theme.horizontalDuration
                        cacheBuffer: 10000
                        spacing: 0

                        property bool _initialized: false
                        function syncIndex(immediate) {
                            var idx = SystemServices.currentPlayerIndex
                            if (idx < 0 || idx >= count) return
                            if (immediate) {
                                var prevDur = highlightMoveDuration
                                highlightMoveDuration = 0
                                currentIndex = idx
                                positionViewAtIndex(idx, ListView.SnapPosition)
                                highlightMoveDuration = prevDur
                            } else if (currentIndex !== idx) {
                                currentIndex = idx
                            }
                        }
                        onCountChanged: {
                            if (!_initialized && count > 0) {
                                _initialized = true
                                syncIndex(true)
                            }
                        }
                        Component.onCompleted: {
                            if (count > 0) {
                                _initialized = true
                                syncIndex(true)
                            }
                        }
                        Connections {
                            target: SystemServices
                            function onCurrentPlayerIndexChanged() { playerCarousel.syncIndex(false) }
                        }

                        delegate: Item {
                            id: delegateRoot
                            required property var modelData
                            required property int index

                            width: playerCarousel.width
                            height: playerCarousel.height

                            readonly property real itemCenter: x + width / 2
                            readonly property real viewCenter: playerCarousel.contentX + playerCarousel.width / 2
                            readonly property real absDist: playerCarousel.width > 0
                                ? Math.min(1.0, Math.abs(itemCenter - viewCenter) / playerCarousel.width)
                                : 0.0
                            readonly property bool hasArt: !!(modelData && modelData.trackArtUrl)
                            readonly property bool artReady: hasArt && delegateImg.status === Image.Ready && delegateImg.implicitWidth > 0 && delegateImg.implicitHeight > 0

                            property real loadedAspect: 1.0
                            property bool _settled: false
                            function updateAspect() {
                                if (!hasArt) {
                                    loadedAspect = 1.0
                                    _settled = true
                                } else if (artReady) {
                                    loadedAspect = Math.max(0.65, Math.min(2.8, delegateImg.implicitWidth / delegateImg.implicitHeight))
                                    _settled = true
                                }
                            }
                            onArtReadyChanged: updateAspect()
                            onHasArtChanged: updateAspect()
                            Component.onCompleted: updateAspect()

                            readonly property real itemWidth: width > 0 ? width : nowPlayingModule.artStageWidth
                            readonly property real imgAspect: artReady
                                ? Math.max(0.65, Math.min(2.8, delegateImg.implicitWidth / delegateImg.implicitHeight))
                                : loadedAspect
                            property real nativeHeight: Math.max(90, Math.round(itemWidth / imgAspect))
                            Behavior on nativeHeight {
                                enabled: delegateRoot._settled
                                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
                            }

                            // Soft SDF alpha mask for card bottom corners.
                            Item {
                                id: delegateMask
                                anchors.fill: delegateImgContainer
                                visible: false
                                layer.enabled: width > 0 && height > 0
                                layer.smooth: true

                                RectangularShadow {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    radius: Theme.cardRadius - 2
                                    blur: 10
                                    spread: 0
                                    color: "white"
                                }
                            }

                            Item {
                                id: delegateImgContainer
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                height: delegateRoot.height > 0
                                    ? Math.min(delegateRoot.height, delegateRoot.nativeHeight)
                                    : delegateRoot.nativeHeight
                                transformOrigin: Item.Center
                                scale: 1.0 - 0.04 * delegateRoot.absDist
                                opacity: 1.0 - 0.35 * delegateRoot.absDist
                                clip: true

                                layer.enabled: width > 0 && height > 0
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: delegateMask
                                    maskThresholdMin: 0.52
                                    maskSpreadAtMin: 0.96
                                }

                                Loader {
                                    anchors.fill: parent
                                    sourceComponent: artPlaceholder
                                    active: !delegateRoot.artReady
                                    visible: active
                                }

                                Image {
                                    id: delegateImg
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: delegateRoot.hasArt ? modelData.trackArtUrl : ""
                                    sourceSize.width: 560
                                    asynchronous: false
                                    smooth: true
                                    mipmap: true
                                    opacity: delegateRoot.artReady ? 1.0 : 0.0
                                    onImplicitWidthChanged: delegateRoot.updateAspect()
                                    onImplicitHeightChanged: delegateRoot.updateAspect()

                                    Behavior on opacity {
                                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    height: Math.min(parent.height, 114)
                                    visible: delegateRoot.artReady
                                    z: 2
                                    gradient: Gradient {
                                        orientation: Gradient.Vertical
                                        GradientStop {
                                            position: 0.0
                                            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.95)
                                        }
                                        GradientStop {
                                            position: 0.42
                                            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.84)
                                        }
                                        GradientStop {
                                            position: 0.74
                                            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.42)
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: "transparent"
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: controlsOverlay
                    anchors.top: carouselPanel.headerBar.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    z: 20

                    RowLayout {
                        id: middleControls
                        anchors.top: parent.top
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 14
                        height: 45
                        spacing: 10

                        ModuleButton {
                            id: playPauseBtn
                            variant: nowPlayingModule.isMediaPlaying ? "light" : "neutral"
                            colorOpacity: 0.96
                            baseColor: nowPlayingModule.isMediaPlaying
                                ? Qt.rgba(pal.base.r, pal.base.g, pal.base.b, 0.96)
                                : Qt.tint(Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.90), Qt.rgba(1, 1, 1, 0.24))
                            hoverColor: {
                                if (!nowPlayingModule.isMediaPlaying)
                                    return Qt.tint(Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.92), Qt.rgba(1, 1, 1, 0.34))
                                var c = _deriveStateColor(pal.base, "hover")
                                return Qt.rgba(c.r, c.g, c.b, 0.98)
                            }
                            pressedColor: {
                                if (!nowPlayingModule.isMediaPlaying)
                                    return Qt.tint(Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.92), Qt.rgba(1, 1, 1, 0.16))
                                var c = _deriveStateColor(pal.base, "pressed")
                                return Qt.rgba(c.r, c.g, c.b, 0.98)
                            }
                            cursorShape: Qt.PointingHandCursor
                            textFont: 25
                            Layout.preferredWidth: 60
                            Layout.preferredHeight: 45
                            Layout.alignment: Qt.AlignTop
                            Layout.fillWidth: false
                            radius: carouselPanel.radius - 6
                            clip: true

                            label: nowPlayingModule.playPauseIcon
                            onClicked: nowPlayingModule.doTogglePlay()

                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: nowPlayingModule.doStop()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            Row {
                                Layout.alignment: Qt.AlignLeft
                                id: indicatorsRow
                                spacing: 4

                                Repeater {
                                    model: nowPlayingModule.playersList

                                    Rectangle {
                                        id: dotDelegate
                                        required property var modelData
                                        required property int index

                                        readonly property bool isActive: index === playerCarousel.currentIndex

                                        width: isActive ? 25 : 10
                                        height: 5
                                        radius: 2.5
                                        color: dotDelegate.isActive ? Theme.palette("light").base : Theme.textPrimary
                                        opacity: dotDelegate.isActive ? 1.0 : (dotMouseArea.containsMouse ? 0.75 : 0.38)

                                        Behavior on width {
                                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on opacity {
                                            NumberAnimation { duration: 150 }
                                        }
                                        Behavior on color {
                                            ColorAnimation { duration: 150 }
                                        }

                                        MouseArea {
                                            id: dotMouseArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (playerCarousel.currentIndex !== dotDelegate.index) {
                                                    SystemServices.selectPlayerByIndex(dotDelegate.index)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Item {
                                id: seekTrack
                                Layout.fillWidth: true
                                implicitHeight: 16

                                property real progressRatio: {
                                    if (nowPlayingModule.trackLength > 0) {
                                        return Math.max(0.0, Math.min(1.0, nowPlayingModule.currentPosition / nowPlayingModule.trackLength))
                                    }
                                    return 0.0
                                }
                                readonly property bool interactiveHovered: seekMouseArea.containsMouse && nowPlayingModule.canSeek

                                Rectangle {
                                    id: seekGroove
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: (seekTrack.interactiveHovered || nowPlayingModule.scrubbing) ? 10 : 8
                                    radius: height / 2
                                    antialiasing: true
                                    color: (seekTrack.interactiveHovered || nowPlayingModule.scrubbing)
                                        ? Qt.tint(Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.86), Qt.rgba(1, 1, 1, 0.42))
                                        : Qt.tint(Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.84), Qt.rgba(1, 1, 1, 0.28))

                                    Behavior on height {
                                        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutBack }
                                    }

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
                                    }

                                    Rectangle {
                                        id: seekFill
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width * seekTrack.progressRatio
                                        height: Math.min(parent.height, width)
                                        radius: height / 2
                                        visible: width > 0
                                        antialiasing: true
                                        color: {
                                            var c = nowPlayingModule.scrubbing
                                                ? Qt.darker(Theme.palette("light").base, 1.4)
                                                : Theme.palette("light").base
                                            return Qt.rgba(c.r, c.g, c.b, 0.98)
                                        }

                                        Behavior on color {
                                            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                                        }

                                        Behavior on width {
                                            enabled: !nowPlayingModule.scrubbing
                                            NumberAnimation { duration: 150; easing.type: Easing.Linear }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: seekMouseArea
                                    anchors.fill: parent
                                    anchors.topMargin: -4
                                    anchors.bottomMargin: -4
                                    hoverEnabled: true
                                    cursorShape: nowPlayingModule.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                                    function updateSeek(mouseX) {
                                        if (!nowPlayingModule.currentPlayer || nowPlayingModule.trackLength <= 0) return
                                        var ratio = Math.max(0.0, Math.min(1.0, mouseX / width))
                                        SystemServices.seekTo(ratio * nowPlayingModule.trackLength)
                                    }

                                    onPressed: function(mouse) {
                                        if (!nowPlayingModule.currentPlayer || nowPlayingModule.trackLength <= 0) return
                                        SystemServices.scrubbing = true
                                        updateSeek(mouse.x)
                                    }

                                    onPositionChanged: function(mouse) {
                                        if (SystemServices.scrubbing) {
                                            updateSeek(mouse.x)
                                        }
                                    }

                                    onReleased: function(mouse) {
                                        if (SystemServices.scrubbing) {
                                            if (nowPlayingModule.currentPlayer && nowPlayingModule.trackLength > 0) {
                                                var ratio = Math.max(0.0, Math.min(1.0, mouse.x / width))
                                                SystemServices.commitSeek(ratio * nowPlayingModule.trackLength)
                                            } else {
                                                SystemServices.scrubbing = false
                                            }
                                        }
                                    }

                                    onCanceled: {
                                        SystemServices.scrubbing = false
                                    }
                                }
                            }

                            Item {
                                id: timestampRow
                                Layout.fillWidth: true
                                implicitHeight: Math.max(posLabel.implicitHeight, lenLabel.implicitHeight, 14)

                                readonly property real gap: 6
                                readonly property real availWidth: Math.max(0, width - gap)
                                readonly property real halfWidth: availWidth / 2

                                Text {
                                    id: posLabel
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: {
                                        if (timestampRow.availWidth <= 0) return 0
                                        var posReq = implicitWidth
                                        var lenReq = lenLabel.implicitWidth
                                        if (posReq + lenReq <= timestampRow.availWidth) return posReq
                                        if (lenReq < timestampRow.halfWidth) return timestampRow.availWidth - lenReq
                                        if (posReq < timestampRow.halfWidth) return posReq
                                        return timestampRow.halfWidth
                                    }
                                    horizontalAlignment: Text.AlignLeft
                                    elide: Text.ElideRight
                                    text: nowPlayingModule.formatTime(nowPlayingModule.currentPosition, nowPlayingModule.trackLength >= 3600, nowPlayingModule.trackLength >= 86400)
                                    font.family: Theme.font
                                    font.pixelSize: (nowPlayingModule.trackLength >= 31536000 || nowPlayingModule.currentPosition >= 31536000) ? 10 : 12
                                    color: Theme.textPrimary
                                    opacity: 0.86
                                }

                                Text {
                                    id: lenLabel
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: {
                                        if (timestampRow.availWidth <= 0) return 0
                                        var posReq = posLabel.implicitWidth
                                        var lenReq = implicitWidth
                                        if (posReq + lenReq <= timestampRow.availWidth) return lenReq
                                        if (posReq < timestampRow.halfWidth) return timestampRow.availWidth - posReq
                                        if (lenReq < timestampRow.halfWidth) return lenReq
                                        return timestampRow.halfWidth
                                    }
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideRight
                                    text: nowPlayingModule.trackLength > 0 ? nowPlayingModule.formatTime(nowPlayingModule.trackLength) : "--:--"
                                    font.family: Theme.font
                                    font.pixelSize: (nowPlayingModule.trackLength >= 31536000 || nowPlayingModule.currentPosition >= 31536000) ? 10 : 12
                                    color: Theme.textPrimary
                                    opacity: 0.86
                                }
                            }
                        }
                    }
                }
        }
        }
    }
}
