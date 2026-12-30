import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications as Notif

import "../elements"
import "../services"

Item {
    id: notifCenter

    readonly property int cardWidth: 350
    readonly property int maxCardHeight: 650

    // Per-item scaled gap avoids layout steps on visibility changes; maxGroupFraction removes trailing gap.
    readonly property int itemGap: 8
    readonly property real maxGroupFraction: {
        var maxF = 0
        for (var i = 0; i < groupRepeater.count; ++i) {
            var g = groupRepeater.itemAt(i)
            if (g && g.groupFraction > maxF) maxF = g.groupFraction
        }
        return maxF
    }
    readonly property real listHeight: Math.max(0, notifColumn.implicitHeight - itemGap * maxGroupFraction)
    readonly property real targetListHeight: {
        var sum = 0
        var hasVisible = false
        var cap = notifCenter.maxCardHeight + itemGap
        for (var i = 0; i < groupRepeater.count; ++i) {
            var g = groupRepeater.itemAt(i)
            if (g && g.targetHeight > 0) {
                sum += g.targetHeight
                hasVisible = true
                if (sum >= cap) break
            }
        }
        return hasVisible ? Math.max(0, sum - itemGap) : 0
    }

    property bool inlineReplyInputFocused: false
    property bool isManuallyOpen: false
    readonly property bool hasActiveToasts: SharedState.hasActiveToasts
    property string screenName: ""

    readonly property int totalCount: SharedState.totalNotificationCount
    readonly property int activeCount: Math.max(0, totalCount - SharedState.dismissingCount)

    Connections {
        target: SharedState
        function onNotificationAddedAtTop() { notifFlickable.contentY = 0 }
    }

    readonly property bool rawHovered: (cornerHoverHandler && cornerHoverHandler.hovered) || (containerRect && containerRect.isHovered === true)
    property bool isHovered: false
    readonly property bool showAllNotifications: isHovered || isManuallyOpen || inlineReplyInputFocused
    readonly property bool isCardOpen: showAllNotifications || hasActiveToasts

    Timer {
        id: _hoverGraceTimer
        interval: 120
        onTriggered: {
            if (!notifCenter.rawHovered) {
                notifCenter.isHovered = false
            }
        }
    }

    onRawHoveredChanged: {
        if (rawHovered) {
            _hoverGraceTimer.stop()
            isHovered = true
        } else if (isHovered) {
            _hoverGraceTimer.restart()
        }
    }

    property int timeTick: 0

    Timer {
        id: timestampRefreshTimer
        interval: 60000
        repeat: true
        running: notifCenter.isCardOpen && notifCenter.totalCount > 0
        onTriggered: notifCenter.timeTick += 1
    }

    onShowAllNotificationsChanged: if (showAllNotifications) timeTick += 1

    onIsCardOpenChanged: {
        if (isCardOpen) {
            timeTick += 1
        } else {
            card.volExpanded = false
            notifFlickable.contentY = 0
        }
    }

    // Bounds for Bar.qml input mask.
    implicitWidth: Math.max(notifGrid.implicitWidth, cornerTrigger.width)
    implicitHeight: Math.max(notifGrid.implicitHeight, cornerTrigger.height)

    width: implicitWidth
    height: implicitHeight

    IpcHandler {
        target: screenName !== "" ? "notifications-" + screenName : "notifications"
        function toggle(): void {
            if (notifCenter.isManuallyOpen) {
                notifCenter.isManuallyOpen = false
            } else if (!SharedState.vramSavingMode) {
                notifCenter.isManuallyOpen = true
            }
        }
        function open(): void {
            if (!SharedState.vramSavingMode) {
                notifCenter.isManuallyOpen = true
            }
        }
        function close(): void {
            notifCenter.isManuallyOpen = false
        }
    }

    GridLayout {
        id: notifGrid
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        columns: 2
        columnSpacing: 0
        rowSpacing: 0

        InverseRadius {
            id: topRadius
            Layout.row: 0
            Layout.column: 1
            Layout.alignment: Qt.AlignRight | Qt.AlignBottom

            cornerPosition: "bottomRight"
            sideAxis: "horizontal"
            sideLength: containerRect.implicitWidth
            sideMaxLength: Math.max(Theme.moduleEdgeRadius, containerRect.implicitWidth - containerRect.topLeftRadius)
            color: containerRect.color
            animated: false
        }

        InverseRadius {
            id: sideRadius
            Layout.row: 1
            Layout.column: 0
            Layout.alignment: Qt.AlignRight | Qt.AlignBottom

            cornerPosition: "bottomRight"
            sideAxis: "vertical"
            sideLength: containerRect.implicitHeight
            sideMaxLength: Math.max(0, containerRect.implicitHeight - Math.min(containerRect.topLeftRadius, containerRect.implicitHeight / 2))
            minRadius: Math.min(Theme.moduleEdgeRadius, containerRect.implicitHeight / 2)
            color: containerRect.color
            expandingH: notifCenter.isCardOpen || containerRect.implicitHeight > 0.1
            expandingV: notifCenter.isCardOpen || containerRect.implicitHeight > 0.1
            animated: false
        }

        Rectangle {
            id: containerRect
            Layout.row: 1
            Layout.column: 1
            Layout.alignment: Qt.AlignRight | Qt.AlignBottom
            Layout.maximumHeight: notifCenter.maxCardHeight + 50

            color: Qt.rgba(Theme.dark.base.r, Theme.dark.base.g, Theme.dark.base.b, Theme.moduleOpacity)
            clip: true
            topLeftRadius: Theme.moduleEdgeRadius + 10

            // Animate outer height from target content height to match implicitWidth on overflow.
            readonly property real chromeHeight: !notifCenter.isCardOpen ? 0
                : (notifCenter.showAllNotifications ? Theme.cardHeaderHeight + 40 : 20)
            readonly property real emptyHeight: (notifCenter.showAllNotifications && notifCenter.activeCount === 0) ? emptyState.implicitHeight : 0

            implicitWidth: notifCenter.isCardOpen ? (notifCenter.showAllNotifications ? (notifCenter.cardWidth + 20) : notifCenter.cardWidth) : Theme.moduleEdgeRadius
            implicitHeight: Math.min(notifCenter.maxCardHeight, chromeHeight + emptyHeight + notifCenter.targetListHeight)

            Behavior on implicitWidth { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint } }
            Behavior on implicitHeight { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint } }

            property bool isHovered: (containerHoverHandler ? containerHoverHandler.hovered : false) || (cardHoverHandler ? cardHoverHandler.hovered : false)

            HoverHandler {
                id: containerHoverHandler
                onHoveredChanged: {
                    if (!containerHoverHandler.hovered && !cornerHoverHandler.hovered) {
                        notifCenter.inlineReplyInputFocused = false
                    }
                }
            }

            OuterShadow {
                x: card.x - pad
                y: card.y - pad
                targetWidth: card.width
                targetHeight: card.height
                radius: card.radius
                shadowEnabled: card.showCenterChrome && card.visible
                shadowColor: card.shadowColor
                shadowBlur: card.shadowBlur
                shadowVerticalOffset: card.shadowVerticalOffset
                shadowHorizontalOffset: card.shadowHorizontalOffset
            }

            BaseCard {
                id: card
                anchors.fill: parent
                anchors.margins: 10

                // Keep card background visible during close so notifications do not jump.
                property bool showCenterChrome: notifCenter.showAllNotifications
                Connections {
                    target: notifCenter
                    function onShowAllNotificationsChanged() {
                        if (notifCenter.showAllNotifications) {
                            card.showCenterChrome = true
                        } else if (notifCenter.hasActiveToasts) {
                            card.showCenterChrome = false
                        }
                    }
                    function onHasActiveToastsChanged() {
                        if (!notifCenter.showAllNotifications && notifCenter.hasActiveToasts) {
                            card.showCenterChrome = false
                        }
                    }
                }
                onVisibleChanged: {
                    if (!visible && !notifCenter.showAllNotifications) {
                        showCenterChrome = false
                    }
                }

                color: showCenterChrome ? defaultColor : "transparent"
                clip: showCenterChrome
                shadowEnabled: false

                opacity: notifCenter.isCardOpen ? 1.0 : 0.0
                visible: opacity > 0

                HoverHandler {
                    id: cardHoverHandler
                }

                Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }

                hasHeader: showCenterChrome
                property bool volExpanded: false

                headerContent: [
                    MouseArea {
                        anchors.fill: parent
                        z: -1
                    },

                    Text {
                        id: notifTitle
                        anchors.centerIn: parent
                        text: "Notifications"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 3
                        font.bold: true
                        opacity: card.volExpanded ? 0.0 : 1.0
                        visible: opacity > 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.horizontalDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    },

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 7
                        spacing: 8


                        Text {
                            id: volumeTitle
                            text: "Volume"
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                            font.bold: true
                            opacity: card.volExpanded ? 1.0 : 0.0
                            visible: opacity > 0
                            Layout.alignment: Qt.AlignVCenter

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.horizontalDuration
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Item {
                            id: volEditorContainer
                            clip: true
                            implicitHeight: 26
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: card.volExpanded ? 165 : 0
                            visible: Layout.preferredWidth > 0 || card.volExpanded
                            opacity: card.volExpanded ? 1.0 : 0.0
                            Layout.alignment: Qt.AlignVCenter

                            Behavior on Layout.preferredWidth {
                                NumberAnimation {
                                    duration: Theme.horizontalDuration
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.horizontalDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 6

                                HeaderButton {
                                    id: volMuteBtn
                                    icon: SharedState.muted ? "󰖁" : "󰕾"
                                    iconColor: SharedState.muted ? Theme.statusRed : Theme.textPrimary
                                    iconSize: 17
                                    implicitHeight: 22
                                    implicitWidth: 22
                                    onClicked: {
                                        SharedState.muted = !SharedState.muted
                                    }
                                }

                                StyledSlider {
                                    Layout.fillWidth: true
                                    sliderHeight: 24
                                    radius: Theme.cardButtonRadius - 6
                                    from: 0.0
                                    to: 1.0
                                    value: SharedState.notifVolume
                                    showText: true
                                    text: SharedState.muted ? "Muted" : Math.round(SharedState.notifVolume * 100) + "%"
                                    textColor: SharedState.muted ? Theme.statusRed : Theme.textPrimary
                                    onValueChanged: {
                                        SharedState.notifVolume = value
                                        if (value > 0 && SharedState.muted) {
                                            SharedState.muted = false
                                        }
                                    }
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }
                        }

                        HeaderButton {
                            id: volToggleBtn
                            icon: !card.volExpanded ? (SharedState.muted ? "󰖁" : "󰕾") : ""
                            iconColor: (!card.volExpanded && SharedState.muted) ? Theme.statusRed : Theme.textPrimary
                            iconSize: 17
                            onClicked: {
                                card.volExpanded = !card.volExpanded
                            }
                        }
                    }
                ]

                Item {
                    id: mainContentArea
                    anchors.top: card.headerBar.bottom
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right

                    layer.enabled: card.showCenterChrome && mainContentArea.width > 1 && mainContentArea.height > 1
                    layer.smooth: true
                    layer.effect: ShaderEffect {
                        fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                        property vector2d itemSize: Qt.vector2d(mainContentArea.width, mainContentArea.height)
                        property vector2d uvScale: Qt.vector2d(1.0, 1.0)
                        property real radius: Math.max(0, card.radius - card.frameWidth)
                        property real brightness: 0.0
                        property real contrast: 0.0
                    }

                    Item {
                        id: emptyState
                        opacity: (notifCenter.showAllNotifications && notifCenter.activeCount === 0) ? 1.0 : 0.0
                        visible: opacity > 0
                        anchors.fill: parent
                        implicitHeight: 110

                        Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "󰂚"
                                color: Theme.textPrimary
                                opacity: 0.35
                                font.family: Theme.font
                                font.pixelSize: 32
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "No notifications"
                                color: Theme.textPrimary
                                opacity: 0.65
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }

                    Flickable {
                        id: notifFlickable
                        visible: notifCenter.totalCount > 0
                        anchors.fill: parent
                        clip: false
                        contentWidth: width
                        contentHeight: notifCenter.listHeight + (card.showCenterChrome ? 20 : 0)
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: notifCenter.showAllNotifications

                        Column {
                            id: notifColumn
                            y: card.showCenterChrome ? 10 : 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: notifCenter.cardWidth - 20
                            spacing: 0
                            topPadding: 0
                            bottomPadding: 0

                            Repeater {
                                id: groupRepeater
                                model: (notifCenter.isCardOpen || card.visible) ? SharedState.groupsModel : null
                                delegate: NotificationGroup {
                                    width: notifColumn.width
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: cornerTrigger
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: Theme.moduleEdgeRadius
        height: Theme.moduleEdgeRadius
        z: 10

        HoverHandler {
            id: cornerHoverHandler
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: notifCenter.isManuallyOpen = !notifCenter.isManuallyOpen
        }
    }

    Component {
        id: toastComponent
        NotificationToast {
            readonly property var _slot: parent ? parent.slotRef : null
            width: parent ? parent.width : 0
            notif: _slot ? _slot.notifData : null
            notifIndex: _slot ? _slot.index : 0
            group: _slot ? _slot.grpRef : null
            onImplicitHeightChanged: {
                if (_slot && implicitHeight > 0 && _slot.cachedHeight !== implicitHeight) {
                    _slot.cachedHeight = implicitHeight
                }
            }
        }
    }

    component NotificationToast: ModuleButton {
        id: toastRow

        property var notif: null
        property int notifIndex: 0
        property var group: null

        readonly property var toastState: SharedState.getActiveToast(toastRow.notif)
        readonly property bool isToastActive: toastState !== null
        readonly property int toastRev: toastState ? toastState.rev : 0
        readonly property int toastDuration: toastState ? toastState.duration : 0
        readonly property bool wantTimerBorder: toastRow.isToastActive && toastRow.toastDuration > 0 && !SharedState.vramSavingMode
        property bool _timerBorderActive: wantTimerBorder
        onWantTimerBorderChanged: if (wantTimerBorder) _timerBorderActive = true

        property string cachedImage: ""
        property double addedAt: 0
        readonly property string timestampText: {
            var _tick = notifCenter.timeTick
            void(_tick)
            return SharedState.formatNotificationTimestamp(toastRow.addedAt)
        }

        readonly property bool hasInlineReply: !!(notif && notif.hasInlineReply)
        readonly property bool hasActions: !!(notif && notif.actions && notif.actions.length > 0)
        readonly property bool isCritical: !!(notif && notif.urgency === Notif.NotificationUrgency.Critical)

        variant: isCritical ? "red" : "neutral"
        radius: group ? Math.max(4, group.cardRadius - group.toastMargin) : Math.max(4, (!notifCenter.showAllNotifications ? Theme.cardRadius : Theme.cardItemRadius) - 6)
        border.width: 0
        clip: true

        readonly property int minCol0Height: (cachedImage !== "" ? 74 : 40)
        implicitHeight: Math.max(contentGrid.implicitHeight + 20, minCol0Height + 20)
        height: implicitHeight

        function syncMeta() {
            var meta = SharedState.getNotificationMeta(toastRow.notif)
            toastRow.addedAt = (meta && meta.addedAt > 0) ? meta.addedAt : Date.now()
            toastRow.cachedImage = (meta && meta.cachedImage) ? meta.cachedImage : ((toastRow.notif && toastRow.notif.image) ? toastRow.notif.image : "")
        }

        onNotifChanged: syncMeta()
        Component.onCompleted: syncMeta()

        onHoveredChanged: {
            if (toastRow.hovered && toastRow.isToastActive) {
                SharedState.dismissActiveToast(toastRow.notif)
            }
        }

        function dismiss() {
            SharedState.dismissNotification(toastRow.notif)
        }

        function submitInlineReply(replyText) {
            if (!toastRow.notif || !toastRow.hasInlineReply) return
            var trimmed = replyText.trim()
            if (trimmed.length === 0) return
            toastRow.notif.sendInlineReply(trimmed)
            SharedState.dismissNotification(toastRow.notif)
        }

        Connections {
            target: toastRow.notif
            function onBodyChanged()    { toastRow.syncMeta() }
            function onSummaryChanged() { toastRow.syncMeta() }
            function onImageChanged()   { toastRow.syncMeta() }
        }

        onClicked: {
            if (bodyText && bodyText.hoveredLink !== "") return
            toastRow.dismiss()
        }

        Text {
            id: timeText
            z: 1
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 15
            anchors.rightMargin: 20
            text: toastRow.timestampText
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 3
            font.bold: true
            color: toastRow.textColor
            opacity: 0.6
        }

        GridLayout {
            id: contentGrid
            anchors.fill: parent
            anchors.margins: 10
            columns: 2
            rowSpacing: 8
            columnSpacing: 10

            Item {
                id: mediaItem
                Layout.row: 0
                Layout.column: 0
                Layout.alignment: Qt.AlignLeft | Qt.AlignTop

                readonly property bool hasAppIcon: !!(toastRow.notif && (toastRow.notif.appIcon !== "" || toastRow.notif.desktopEntry !== ""))
                readonly property bool hasImage: toastRow.cachedImage !== ""
                readonly property int mainSize: hasImage ? 68 : 40
                readonly property int badgeSize: 26

                Layout.preferredWidth: mainSize + (hasImage ? 6 : 0)
                Layout.preferredHeight: mainSize + (hasImage ? 6 : 0)

                Loader {
                    active: mediaItem.hasImage
                    width: mediaItem.mainSize
                    height: mediaItem.mainSize
                    sourceComponent: Item {
                        Image {
                            id: sentImageRaw
                            anchors.fill: parent
                            source: toastRow.cachedImage
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            cache: true
                            asynchronous: true
                            sourceSize.width: 160
                            sourceSize.height: 160
                            visible: false
                        }

                        ShaderEffect {
                            anchors.fill: parent
                            fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                            visible: sentImageRaw.status === Image.Ready
                            property var source: sentImageRaw
                            readonly property real _srcAspect: (sentImageRaw.implicitWidth > 0 && sentImageRaw.implicitHeight > 0) ? (sentImageRaw.implicitWidth / sentImageRaw.implicitHeight) : 1.0
                            readonly property real _dstAspect: (width > 0 && height > 0) ? (width / height) : 1.0
                            property vector2d itemSize: Qt.vector2d(width, height)
                            property vector2d uvScale: _srcAspect > _dstAspect
                                ? Qt.vector2d(_dstAspect / _srcAspect, 1.0)
                                : Qt.vector2d(1.0, _srcAspect / _dstAspect)
                            property real radius: Theme.cardButtonRadius
                            property real brightness: 0.0
                            property real contrast: 0.0
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (toastRow.cachedImage.startsWith("file://") || toastRow.cachedImage.startsWith("/")) {
                                    Qt.openUrlExternally(toastRow.cachedImage)
                                } else {
                                    toastRow.dismiss()
                                }
                            }
                        }
                    }
                }

                Item {
                    id: appIconBox
                    visible: mediaItem.hasAppIcon || !mediaItem.hasImage
                    width: mediaItem.hasImage ? mediaItem.badgeSize : mediaItem.mainSize
                    height: width
                    x: mediaItem.hasImage ? parent.width - width : 0
                    y: mediaItem.hasImage ? parent.height - height : 0

                    // Backing separates badge from sent image.
                    Rectangle {
                        visible: mediaItem.hasImage
                        anchors.fill: parent
                        radius: width / 2
                        color: Qt.rgba(0.08, 0.06, 0.12, 0.92)
                    }

                    Image {
                        id: appIconImage
                        anchors.fill: parent
                        anchors.margins: mediaItem.hasImage ? 4 : 2
                        source: {
                            var icon = toastRow.notif ? toastRow.notif.appIcon : ""
                            if (icon !== "") {
                                if (icon.indexOf("/") !== -1 || icon.startsWith("file:")) return icon
                                return "image://icon/" + icon
                            }
                            var desktop = toastRow.notif ? toastRow.notif.desktopEntry : ""
                            if (desktop !== "") {
                                if (desktop.indexOf("/") !== -1 || desktop.startsWith("file:")) return desktop
                                return "image://icon/" + desktop
                            }
                            return ""
                        }
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        cache: true
                        asynchronous: true
                        sourceSize.width: 64
                        sourceSize.height: 64
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: appIconImage.status !== Image.Ready || appIconImage.source == ""
                        text: "󰂚"
                        font.family: Theme.font
                        font.pixelSize: mediaItem.hasImage ? 13 : 22
                        color: toastRow.textColor
                        opacity: 0.8
                    }
                }
            }

            ColumnLayout {
                Layout.row: 0
                Layout.column: 1
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                spacing: 3

                Text {
                    readonly property string raw: toastRow.notif ? toastRow.notif.summary : ""
                    readonly property bool isRich: raw.indexOf("<") !== -1 || raw.indexOf("&") !== -1
                    visible: raw !== ""
                    text: raw
                    textFormat: isRich ? Text.StyledText : Text.PlainText
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 2
                    font.bold: true
                    color: toastRow.textColor
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    Layout.fillWidth: true
                    Layout.rightMargin: Math.max(40, Math.ceil(timeText.implicitWidth) + 18)
                }
            }

            ColumnLayout {
                Layout.row: 1
                Layout.column: 0
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignLeft | Qt.AlignTop
                spacing: 5

                Text {
                    id: bodyText
                    readonly property string raw: (toastRow.notif && toastRow.notif.body) ? String(toastRow.notif.body) : ""
                    readonly property bool isRich: raw.indexOf("<") !== -1 || raw.indexOf("&") !== -1
                    visible: raw !== ""
                    text: isRich ? raw.replace(/\n/g, "<br>") : raw
                    textFormat: isRich ? Text.StyledText : Text.PlainText
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                    color: toastRow.textColor
                    linkColor: Theme.statusBlue
                    opacity: 0.85
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    elide: Text.ElideRight
                    maximumLineCount: 5
                    Layout.fillWidth: true

                    onLinkActivated: link => Qt.openUrlExternally(link)

                    HoverHandler {
                        cursorShape: (bodyText.hoveredLink !== "") ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }

                ModuleButton {
                    variant: "neutral"
                    visible: bodyText.visible && (bodyText.truncated || bodyText.maximumLineCount > 5)
                    label: bodyText.maximumLineCount === 5 ? "Show More" : "Show Less"
                    radius: Theme.moduleEdgeRadius / 2
                    implicitHeight: 20
                    border.width: 2
                    textFont: Theme.fontSize - 3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bodyText.maximumLineCount = bodyText.maximumLineCount === 5 ? 1000 : 5
                }
            }

            Loader {
                Layout.row: 2
                Layout.column: 0
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                active: toastRow.hasActions
                visible: active
                sourceComponent: Flickable {
                    clip: true
                    contentWidth: actionRow.implicitWidth
                    contentHeight: 26
                    interactive: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: actionRow
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            model: toastRow.notif ? toastRow.notif.actions : []
                            delegate: ModuleButton {
                                variant: "neutral"
                                label: modelData.text
                                border.width: 2
                                height: 24
                                radius: Theme.moduleEdgeRadius / 2
                                textFont: Theme.fontSize - 2
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.invoke()
                            }
                        }
                    }
                }
            }

            Loader {
                Layout.row: 3
                Layout.column: 0
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                active: toastRow.hasInlineReply
                visible: active
                sourceComponent: ModuleButton {
                    variant: "neutral"
                    noHoverColorChange: true
                    radius: Theme.moduleEdgeRadius / 2
                    cursorShape: Qt.PointingHandCursor

                    Component.onDestruction: if (replyInput.activeFocus) notifCenter.inlineReplyInputFocused = false

                    TextInput {
                        id: replyInput
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.palette("neutral").text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: (toastRow.notif && toastRow.notif.inlineReplyPlaceholder !== "")
                                    ? toastRow.notif.inlineReplyPlaceholder
                                    : "Reply..."
                            color: Theme.palette("neutral").text
                            opacity: 0.7
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                            visible: !replyInput.text.length
                        }

                        Keys.onReturnPressed: {
                            notifCenter.inlineReplyInputFocused = false
                            var txt = replyInput.text
                            replyInput.text = ""
                            toastRow.submitInlineReply(txt)
                        }
                        onActiveFocusChanged: notifCenter.inlineReplyInputFocused = activeFocus
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            z: 5
            active: toastRow._timerBorderActive
            sourceComponent: BorderProgressIndicator {
                id: notifTimerBorder
                progress: 1.0
                unwind: true
                active: toastRow.wantTimerBorder && progress > 0.002
                radius: toastRow.radius
                accentColor: toastRow.group ? toastRow.group.appAccent : Theme.palettePaper

                property int lastSyncedRev: 0

                onOpacityChanged: if (opacity <= 0.001 && !toastRow.wantTimerBorder) toastRow._timerBorderActive = false

                function syncTimerAnimation() {
                    timerSeqAnim.stop()
                    resetPulse()

                    var state = SharedState.getActiveToast(toastRow.notif)
                    if (SharedState.vramSavingMode || !state || state.duration <= 0 || state.expireAt <= 0) {
                        if (!state || state.duration <= 0 || state.expireAt <= 0) lastSyncedRev = 0
                        return
                    }

                    var remaining = Math.max(0, state.expireAt - Date.now())
                    if (remaining <= 0) {
                        progress = 0.0
                        lastSyncedRev = state.rev
                        return
                    }

                    var isUpdate = lastSyncedRev > 0 && lastSyncedRev !== state.rev
                    var shouldRefill = isUpdate && progress > 0.01 && progress < 0.98 && remaining > 260
                    lastSyncedRev = state.rev

                    var targetProgress = Math.max(0, Math.min(1, remaining / state.duration))
                    if (shouldRefill) {
                        refillAnim.from = progress
                        refillAnim.to = targetProgress
                        refillAnim.duration = 180
                        drainAnim.from = targetProgress
                        drainAnim.to = 0.0
                        drainAnim.duration = Math.max(1, Math.round(remaining - 180))
                        timerSeqAnim.restart()
                        pulse()
                    } else {
                        refillAnim.from = targetProgress
                        refillAnim.to = targetProgress
                        refillAnim.duration = 0
                        progress = targetProgress
                        drainAnim.from = targetProgress
                        drainAnim.to = 0.0
                        drainAnim.duration = Math.max(1, Math.round(remaining))
                        timerSeqAnim.restart()
                        if (isUpdate) pulse()
                    }
                }

                Component.onCompleted: syncTimerAnimation()

                Connections {
                    target: toastRow
                    function onToastRevChanged() { notifTimerBorder.syncTimerAnimation() }
                    function onNotifChanged() {
                        notifTimerBorder.lastSyncedRev = 0
                        notifTimerBorder.syncTimerAnimation()
                    }
                }

                Connections {
                    target: SharedState
                    function onVramSavingModeChanged() { notifTimerBorder.syncTimerAnimation() }
                }

                SequentialAnimation {
                    id: timerSeqAnim
                    NumberAnimation { id: refillAnim; target: notifTimerBorder; property: "progress"; easing.type: Easing.OutCubic }
                    NumberAnimation { id: drainAnim; target: notifTimerBorder; property: "progress"; easing.type: Easing.Linear }
                }
            }
        }
    }

    component NotificationGroup: Item {
        id: grp

        required property string appName
        readonly property bool expanded: SharedState.isGroupExpanded(grp.appName)

        ListModel { id: appNotifsModel }
        property var newest: null
        property int totalInGroup: 0
        property int activeGroupCount: 0
        property var firstActiveNotif: null

        function syncAppNotifs() {
            if (!notifCenter.isCardOpen && card.visible) return
            var all = SharedState.notificationsOf(grp.appName)
            var active = 0
            var first = null
            for (var i = 0; i < all.length; ++i) {
                if (!SharedState.isNotificationDismissing(all[i])) {
                    active += 1
                    if (!first) first = all[i]
                }
            }
            grp.newest = all.length > 0 ? all[0] : null
            grp.totalInGroup = all.length
            grp.activeGroupCount = active
            grp.firstActiveNotif = first

            var dispCount = active > 0 ? active : all.length
            var filtered = []
            if (notifCenter.showAllNotifications) {
                if (grp.expanded || dispCount <= 1 || !first) {
                    filtered = all
                } else {
                    for (var j = 0; j < all.length; ++j) {
                        var n = all[j]
                        if (n === first || SharedState.isNotificationDismissing(n)) filtered.push(n)
                    }
                }
            } else {
                for (var k = 0; k < all.length; ++k) {
                    var tn = all[k]
                    if (SharedState.isToastActive(tn) || SharedState.isNotificationDismissing(tn)) filtered.push(tn)
                }
            }
            SharedState.syncModel(appNotifsModel, "notifData", filtered)
        }

        Component.onCompleted: syncAppNotifs()
        onExpandedChanged: syncAppNotifs()

        Connections {
            target: SharedState
            function onNotificationListChanged() { grp.syncAppNotifs() }
            function onDismissingNotifsChanged() { grp.syncAppNotifs() }
            function onActiveToastsChanged() { if (!notifCenter.showAllNotifications) grp.syncAppNotifs() }
        }

        Connections {
            target: notifCenter
            function onShowAllNotificationsChanged() { grp.syncAppNotifs() }
        }

        function dismissGroup() {
            SharedState.dismissGroup(grp.appName)
        }

        readonly property int count: appNotifsModel.count
        readonly property int displayCount: activeGroupCount > 0 ? activeGroupCount : totalInGroup
        readonly property bool grouped: displayCount > 1
        readonly property bool hasCritical: !!(firstActiveNotif && firstActiveNotif.urgency === Notif.NotificationUrgency.Critical)
        readonly property int headerHeight: 34
        readonly property int peekHeight: 10
        readonly property int toastGap: 5
        readonly property int innerPad: 5
        readonly property int toastMargin: groupCard.frameWidth + innerPad
        readonly property alias cardRadius: groupCard.radius

        // Visible fraction (0..1) driven by active toasts.
        readonly property real groupFraction: {
            var maxF = 0
            for (var i = 0; i < toastsRepeater.count; ++i) {
                var item = toastsRepeater.itemAt(i)
                if (item && item.toastFraction > maxF) maxF = item.toastFraction
            }
            return maxF
        }
        readonly property real targetHeight: {
            var sum = 0
            var hasVisible = false
            var cap = notifCenter.maxCardHeight + notifCenter.itemGap
            for (var i = 0; i < toastsRepeater.count; ++i) {
                var item = toastsRepeater.itemAt(i)
                if (item && item.targetSlotHeight > 0) {
                    sum += item.targetSlotHeight
                    hasVisible = true
                    if (sum >= cap) break
                }
            }
            if (!hasVisible) return 0
            var targetToasts = Math.max(0, sum - toastGap)
            var targetPeek = (notifCenter.showAllNotifications && grouped && !expanded) ? peekHeight : 0
            return (headerHeight + innerPad) + targetToasts + targetPeek + toastMargin + notifCenter.itemGap
        }

        readonly property real headerSlot: (headerHeight + innerPad) * groupFraction
        property real peekBase: (notifCenter.showAllNotifications && grouped && !expanded) ? peekHeight : 0
        Behavior on peekBase { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint } }
        readonly property real peekSlot: peekBase * groupFraction
        readonly property real cardBottomPad: toastMargin * groupFraction

        readonly property real toastsHeight: Math.max(0, toastsCol.implicitHeight - toastGap * groupFraction)
        readonly property real bodyHeight: headerSlot + toastsHeight + peekSlot + cardBottomPad
        height: bodyHeight + notifCenter.itemGap * groupFraction
        visible: count > 0 && height > 0
        clip: false

        readonly property string iconSource: {
            var n = grp.newest
            if (!n) return ""
            var icon = n.appIcon !== "" ? n.appIcon : n.desktopEntry
            if (!icon) return ""
            if (icon.indexOf("/") !== -1 || icon.startsWith("file:")) return icon
            return "image://icon/" + icon
        }
        readonly property color appAccent: Theme.hashedAccent(grp.appName)

        BaseCard {
            id: groupCard
            width: parent.width
            height: grp.bodyHeight
            y: 0
            visible: grp.count > 0 && grp.groupFraction > 0
            opacity: grp.groupFraction
            shadowEnabled: true

            hasHeader: true
            headerHeight: grp.headerHeight
            variant: grp.hasCritical ? "red" : "light"
            accent: grp.hasCritical ? pal.base : grp.appAccent
            color: glassColor(0.05, 0.84)
            headerColor: glassColor(grp.hasCritical ? 0.36 : 0.24, grp.hasCritical ? 0.48 : 0.64)
            radius: !notifCenter.showAllNotifications ? Theme.cardRadius : Theme.cardItemRadius
            Behavior on radius { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic } }

            headerContent: [
                MouseArea {
                    anchors.fill: parent
                    enabled: grp.grouped
                    cursorShape: grp.grouped ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: SharedState.toggleGroupExpanded(grp.appName)
                },

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 8

                    Image {
                        id: groupIcon
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        cache: true
                        asynchronous: true
                        sourceSize.width: 32
                        sourceSize.height: 32
                        visible: status === Image.Ready
                        source: grp.iconSource
                    }

                    Text {
                        visible: !groupIcon.visible
                        text: "󰂚"
                        color: Theme.textPrimary
                        opacity: 0.8
                        font.family: Theme.font
                        font.pixelSize: 15
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: grp.appName
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: Math.max(18, badgeText.implicitWidth + 10)
                        radius: height / 2
                        color: groupCard.accent
                        Behavior on color { ColorAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }

                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: grp.displayCount
                            color: Theme.paletteInk
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 3
                            font.bold: true
                        }
                    }

                    HeaderButton {
                        icon: "󰆴"
                        iconColor: Theme.textPrimary
                        iconSize: 15
                        implicitHeight: 24
                        implicitWidth: 24
                        Layout.alignment: Qt.AlignVCenter
                        onClicked: grp.dismissGroup()
                    }

                    HeaderButton {
                        visible: grp.grouped
                        icon: grp.expanded ? "󰅃" : "󰅀"
                        iconColor: Theme.textPrimary
                        iconSize: 17
                        implicitHeight: 24
                        implicitWidth: 24
                        Layout.alignment: Qt.AlignVCenter
                        onClicked: SharedState.toggleGroupExpanded(grp.appName)
                    }
                }
            ]

            Item {
                id: groupContent
                y: grp.headerSlot
                width: parent.width
                height: grp.toastsHeight + grp.peekSlot + grp.cardBottomPad

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: grp.toastsHeight + 2
                    width: parent.width - grp.toastMargin * 2 - 12
                    height: 6
                    radius: Math.max(3, groupCard.radius - grp.toastMargin)
                    color: Qt.rgba(Theme.palette("neutral").base.r, Theme.palette("neutral").base.g, Theme.palette("neutral").base.b, Theme.moduleOpacity * 0.25)
                    border.width: 0
                    visible: grp.peekSlot > 0
                    opacity: grp.peekSlot / grp.peekHeight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SharedState.setGroupExpanded(grp.appName, true)
                    }
                }

                Column {
                    id: toastsCol
                    anchors.left: parent.left
                    anchors.leftMargin: grp.toastMargin
                    anchors.right: parent.right
                    anchors.rightMargin: grp.toastMargin
                    spacing: 0

                    Repeater {
                        id: toastsRepeater
                        model: appNotifsModel
                        delegate: Item {
                            id: slot
                            required property var notifData
                            required property int index
                            readonly property var grpRef: grp

                            readonly property bool isDismissing: SharedState.isNotificationDismissing(slot.notifData)
                            readonly property bool shouldBeVisible: !isDismissing && (
                                notifCenter.showAllNotifications
                                    ? (grp.expanded || !grp.grouped || grp.firstActiveNotif === slot.notifData)
                                    : SharedState.isToastActive(slot.notifData)
                            )
                            readonly property bool isFresh: (Date.now() - SharedState.getAddedAt(slot.notifData)) < 250
                            property bool ready: !isFresh
                            property real cachedHeight: 80
                            Component.onCompleted: if (slot.isFresh) Qt.callLater(() => slot.ready = true)

                            // Use constant header height here so inViewport does not cycle through groupFraction.
                            readonly property real itemTop: grp.y + grp.headerHeight + grp.innerPad + slot.y
                            readonly property real viewH: Math.max(notifFlickable.height, notifCenter.maxCardHeight)
                            readonly property bool inViewport: itemTop + cachedHeight >= notifFlickable.contentY - 120
                                && itemTop <= notifFlickable.contentY + viewH + 120

                            readonly property real rawHeight: toastLoader.item ? toastLoader.item.implicitHeight : cachedHeight
                            readonly property real targetSlotHeight: shouldBeVisible ? (rawHeight + grp.toastGap) : 0
                            readonly property real toastFraction: (targetSlotHeight > 0 && height > 0) ? Math.min(1, height / targetSlotHeight) : 0

                            width: toastsCol.width
                            height: (shouldBeVisible && ready) ? (rawHeight + grp.toastGap) : 0
                            opacity: (shouldBeVisible && ready) ? 1.0 : 0.0
                            visible: height > 0
                            clip: isDismissing || !ready

                            Behavior on height {
                                enabled: slot.isFresh || slot.isDismissing
                                NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
                            }
                            Behavior on opacity {
                                enabled: slot.isFresh || slot.isDismissing
                                NumberAnimation { duration: Theme.verticalDuration / 2; easing.type: Easing.OutCubic }
                            }

                            Loader {
                                id: toastLoader
                                width: parent.width
                                readonly property var slotRef: slot
                                active: slot.inViewport
                                sourceComponent: toastComponent
                            }
                        }
                    }
                }
            }
        }
    }
}
