import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects

import "../elements"
import "../services"

ExpandableModule {
    id: root


    readonly property real   temperature:    SharedState.weatherTemperature
    readonly property string weatherIcon:    SharedState.weatherIcon
    readonly property string weatherDesc:    SharedState.weatherDesc
    readonly property bool   isDay:          SharedState.weatherIsDay
    readonly property bool   loaded:         SharedState.weatherLoaded
    readonly property bool   isUpdating:     SharedState.weatherUpdating
    readonly property var    hourlyForecast: SharedState.weatherHourlyForecast
    readonly property var    dailyForecast:  SharedState.weatherDailyForecast
    readonly property string timeAgoText:    SharedState.weatherTimeAgo

    function fetchWeather() {
        SharedState.fetchWeather()
    }

    function weatherAccentColor(icon) {
        if (icon === "󰖙" || icon === "󰖔") return Theme.statusYellow
        if (icon === "󰖕" || icon === "󰼱") return Theme.paletteAccent
        if (icon === "󰖗") return Theme.statusBlue
        if (icon === "󰼶" || icon === "󰙿") return Qt.lighter(Theme.statusBlue, 1.32)
        if (icon === "󰖓") return Theme.statusRed
        return Theme.palettePaper
    }

    function tempColor(t) {
        function lerpColor(a, b, f) {
            var k = Math.max(0, Math.min(1, f))
            return Qt.rgba(
                a.r + (b.r - a.r) * k,
                a.g + (b.g - a.g) * k,
                a.b + (b.b - a.b) * k,
                1.0
            )
        }
        var cCold = Qt.lighter(Theme.statusBlue, 1.3)
        var cCool = Theme.statusBlue
        var cMild = Theme.statusGreen
        var cWarm = Theme.statusYellow
        var cHot = Theme.statusRed

        if (t <= 0) return cCold
        if (t <= 10) return lerpColor(cCold, cCool, t / 10)
        if (t <= 18) return lerpColor(cCool, cMild, (t - 10) / 8)
        if (t <= 25) return lerpColor(cMild, cWarm, (t - 18) / 7)
        if (t <= 33) return lerpColor(cWarm, cHot, (t - 25) / 8)
        return cHot
    }

    cardWidth: 310
    naturalWidth: Math.max(80, Math.round(weatherPillRow.implicitWidth + 30))
    dropdownAlignment: "center"

    pillPercent: 0
    pillVariant: "neutral"
    expandedPillLabel: "Weather"

    pillContent: RowLayout {
        id: weatherPillRow
        anchors.centerIn: parent
        spacing: 8

        Text {
            text: root.weatherIcon
            color: Theme.textPrimary
            font.family: Theme.font
            font.pixelSize: Theme.fontSize + 2
            verticalAlignment: Text.AlignVCenter
        }

        Text {
            text: root.loaded ? root.temperature + "°C" : "—"
            color: Theme.textPrimary
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.bold: true
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: Theme.textPrimary
            opacity: 0.2
            visible: root.loaded
        }

        Text {
            id: descText
            text: root.isUpdating ? "Updating..." : (root.loaded ? root.weatherDesc : "Loading")
            color: Theme.textPrimary
            opacity: 0.7
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 1
            font.bold: false
            verticalAlignment: Text.AlignVCenter
        }
    }

    dropdownComponent: Component {
        ColumnLayout {
            spacing: Theme.cardMargin

            ListButton {
            id: updateBtn
                    Layout.fillWidth: true
                    implicitHeight: 38
                    icon: "󰑐"
                    iconSize: 16
                    iconSpinning: root.isUpdating
                    text: root.isUpdating ? "Updating..." : "Update Forecast"
                    variant: root.isUpdating ? "blue" : "light"
                    active: root.isUpdating
                    clickable: !root.isUpdating
                    hoverEnabled: !root.isUpdating
                    cursorShape: root.isUpdating ? Qt.ArrowCursor : Qt.PointingHandCursor
                    rightPadding: 12
                    onClicked: root.fetchWeather()

                    trailing: Text {
                        visible: !root.isUpdating && root.timeAgoText !== ""
                        text: root.timeAgoText
                        color: updateBtn.primaryTextColor
                        opacity: updateBtn.lit ? 0.8 : 0.55
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }
                }

                BaseCard {
                    id: hourlyCard
                    Layout.fillWidth: true
                    implicitHeight: hourlyCard.headerBar.height + 165
                    hasHeader: true

                    headerContent: [
                        Text {
                            id: hourlyTitle
                            text: "Hourly"
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                            font.bold: true
                            anchors.centerIn: parent
                        },

                        Text {
                            text: "Reset"
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                            opacity: graphFlickable.contentX > 10 ? 0.6 : 0
                            anchors.right: parent.right
                            anchors.rightMargin: 15
                            anchors.verticalCenter: parent.verticalCenter
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -10
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    resetAnim.start();
                                }
                            }

                            NumberAnimation {
                                id: resetAnim
                                target: graphFlickable
                                property: "contentX"
                                to: 0
                                duration: 250
                                easing.type: Easing.OutCubic
                            }
                        }
                    ]

                    Flickable {
                        id: graphFlickable
                        anchors.top: hourlyCard.headerBar.bottom
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        
                        contentWidth: graphContainer.width
                        contentHeight: height
                        clip: true
                        
                        ScrollBar.horizontal: ScrollBar {
                            contentItem: Rectangle {
                                implicitHeight: 4
                                radius: 2
                                color: Theme.textPrimary
                                opacity: 0.5
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                                    graphFlickable.contentX = Math.max(0, graphFlickable.contentX - 50)
                                } else {
                                    graphFlickable.contentX = Math.min(graphFlickable.contentWidth - graphFlickable.width, graphFlickable.contentX + 50)
                                }
                            }
                        }

                        Item {
                            id: graphContainer
                            height: parent.height - 15
                            anchors.top: parent.top
                            width: Math.max(graphFlickable.width, root.hourlyForecast.length * 50)

                        property var model: root.hourlyForecast
                        property real minTemp: 0
                        property real maxTemp: 0

                        onModelChanged: {
                            if (!model || model.length === 0) return;
                            var mn = model[0].temp;
                            var mx = model[0].temp;
                            for (var i = 1; i < model.length; i++) {
                                if (model[i].temp < mn) mn = model[i].temp;
                                if (model[i].temp > mx) mx = model[i].temp;
                            }
                            if (mn === mx) { mn -= 1; mx += 1; }
                            minTemp = mn;
                            maxTemp = mx;
                            if (graphCanvas.available) graphCanvas.requestPaint();
                        }

                        Canvas {
                            id: graphCanvas
                            anchors.fill: parent
                            property bool available: true

                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            property real sidePadding: 20
                            property real topPadding: 45
                            property real bottomPadding: 20
                            property real graphWidth: Math.max(10, width - 2 * sidePadding)
                            property real graphHeight: Math.max(10, height - topPadding - bottomPadding)

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                var m = graphContainer.model;
                                if (!m || m.length === 0) return;

                                var tempRange = graphContainer.maxTemp - graphContainer.minTemp;
                                if (tempRange === 0) tempRange = 1;
                                var stepX = graphWidth / (m.length - 1);

                                function getPt(idx) {
                                    if (idx < 0) idx = 0;
                                    if (idx >= m.length) idx = m.length - 1;
                                    return {
                                        x: sidePadding + idx * stepX,
                                        y: topPadding + graphHeight - ((m[idx].temp - graphContainer.minTemp) / tempRange) * graphHeight
                                    };
                                }

                                function drawSpline() {
                                    var p0 = getPt(0);
                                    ctx.moveTo(p0.x, p0.y);
                                    for (var i = 0; i < m.length - 1; i++) {
                                        var pm1 = getPt(i - 1);
                                        var pi = getPt(i);
                                        var pp1 = getPt(i + 1);
                                        var pp2 = getPt(i + 2);
                                        
                                        // tx: horizontal tension, ty: vertical spline tension.
                                        var tx = 0.25;
                                        var ty = 0.15;
                                        ctx.bezierCurveTo(
                                            pi.x + (pp1.x - pm1.x) * tx, pi.y + (pp1.y - pm1.y) * ty,
                                            pp1.x - (pp2.x - pi.x) * tx, pp1.y - (pp2.y - pi.y) * ty,
                                            pp1.x, pp1.y
                                        );
                                    }
                                }

                                ctx.beginPath();
                                drawSpline();
                                ctx.lineTo(sidePadding + graphWidth, height - bottomPadding + 15);
                                ctx.lineTo(sidePadding, height - bottomPadding + 15);
                                ctx.closePath();

                                var gradient = ctx.createLinearGradient(0, 0, 0, height);
                                gradient.addColorStop(0, Theme.textPrimary.toString());
                                gradient.addColorStop(1, "transparent");
                                ctx.fillStyle = gradient;
                                ctx.globalAlpha = 0.15;
                                ctx.fill();
                                ctx.globalAlpha = 1.0;

                                ctx.beginPath();
                                drawSpline();
                                ctx.strokeStyle = Theme.textPrimary.toString();
                                ctx.lineWidth = 2.5;
                                ctx.stroke();

                                ctx.fillStyle = Theme.textPrimary.toString();
                                for (var i = 0; i < m.length; i++) {
                                    var pt = getPt(i);
                                    ctx.beginPath();
                                    ctx.arc(pt.x, pt.y, 3.5, 0, 2 * Math.PI);
                                    ctx.fill();
                                }
                            }
                        }

                        Repeater {
                            model: graphContainer.model
                            delegate: Item {
                                x: graphCanvas.sidePadding + index * (graphCanvas.graphWidth / Math.max(1, graphContainer.model.length - 1))
                                y: 0
                                width: 0
                                height: graphContainer.height

                                Column {
                                    anchors.bottom: dotPoint.top
                                    anchors.bottomMargin: 6
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 4
                                    Text {
                                        text: modelData.icon
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize + 2
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                    Text {
                                        text: modelData.temp + "°"
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 1
                                        font.bold: true
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                }

                                Item {
                                    id: dotPoint
                                    y: {
                                        var tempRange = graphContainer.maxTemp - graphContainer.minTemp;
                                        if (tempRange === 0) tempRange = 1;
                                        return graphCanvas.topPadding + graphCanvas.graphHeight - ((modelData.temp - graphContainer.minTemp) / tempRange) * graphCanvas.graphHeight;
                                    }
                                    width: 1
                                    height: 1
                                }

                                Text {
                                    text: modelData.time
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 2
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    opacity: 0.6
                                }
                            }
                        }
                    }
                    }
                }

                BaseCard {
                    id: dailyCard
                    Layout.fillWidth: true
                    implicitHeight: dailyCard.headerBar.height + 140
                    hasHeader: true

                    headerContent: [
                        Text {
                            id: dailyTitle
                            text: "10-Day"
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                            font.bold: true
                            anchors.centerIn: parent
                        },

                        Text {
                            text: "Reset"
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                            opacity: carousel.currentIndex > 2 ? 0.6 : 0
                            anchors.right: parent.right
                            anchors.rightMargin: 15
                            anchors.verticalCenter: parent.verticalCenter
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -10
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    carousel.currentIndex = 2;
                                }
                            }
                        }
                    ]

                    ListView {
                        id: carousel
                        anchors.top: dailyCard.headerBar.bottom
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 5
                        anchors.bottomMargin: 8
                        anchors.leftMargin: dailyCard.frameWidth
                        anchors.rightMargin: dailyCard.frameWidth
                        clip: true
                        model: root.dailyForecast
                        orientation: ListView.Horizontal
                        currentIndex: 2
                        
                        onCurrentIndexChanged: {
                            if (currentIndex < 2) {
                                currentIndex = 2
                            }
                            if (currentIndex > root.dailyForecast.length - 2) {
                                currentIndex = root.dailyForecast.length - 2
                            }
                        }
                    
                        preferredHighlightBegin: carousel.width / 2 - 37.5
                        preferredHighlightEnd: carousel.width / 2 + 37.5
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        snapMode: ListView.SnapToItem
                        
                        spacing: 15

                        readonly property real weekMinTemp: {
                            var list = root.dailyForecast
                            if (!list || list.length === 0) return 0
                            var mn = list[0].minTemp
                            for (var i = 1; i < list.length; i++) {
                                if (list[i].minTemp < mn) mn = list[i].minTemp
                            }
                            return mn
                        }

                        readonly property real weekMaxTemp: {
                            var list = root.dailyForecast
                            if (!list || list.length === 0) return 1
                            var mx = list[0].maxTemp
                            for (var i = 1; i < list.length; i++) {
                                if (list[i].maxTemp > mx) mx = list[i].maxTemp
                            }
                            return mx
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                                    if (carousel.currentIndex > 2)
                                        carousel.decrementCurrentIndex()
                                } else {
                                    carousel.incrementCurrentIndex()
                                }
                            }
                        }
                        
                        delegate: Item {
                            id: delegateRoot
                            width: 70
                            height: carousel.height
                            
                            property real itemCenter: x + width / 2
                            property real viewCenter: carousel.contentX + carousel.width / 2
                            property real centerDist: itemCenter - viewCenter
                            
                            // Deadzone keeps 3 cards in full focus (85px pitch).
                            property real absCenterDist: Math.abs(centerDist)
                            property real outOfFocusDist: Math.max(0, absCenterDist - 85)
                            
                            property real absDist: Math.min(1.0, outOfFocusDist / 85)
                            readonly property real dir: centerDist < 0 ? -1 : 1

                            readonly property bool isToday: modelData.day === "Today"
                            readonly property bool isPast: index < 2
                            readonly property real centerFocus: Math.max(0, 1.0 - absCenterDist / 90)
                            readonly property color accentColor: root.weatherAccentColor(modelData.icon)
                            readonly property bool isHovered: cardMouse.containsMouse && !isPast
                            
                            z: 100 - absDist * 100
                            
                            Item {
                                width: 70
                                height: 96
                                anchors.centerIn: parent
                                opacity: 1.0 - delegateRoot.absDist * delegateRoot.absDist
                                visible: opacity > 0.01
                                
                                // Base 1.1 scale in focus zone plus 0.1 at center.
                                scale: 1.1 - 0.4 * delegateRoot.absDist + delegateRoot.centerFocus * 0.1
                                
                                transform: Translate {
                                    x: -delegateRoot.dir * (delegateRoot.absDist * delegateRoot.absDist * 75 + Math.max(0, delegateRoot.outOfFocusDist - 85))
                                }
                                
                                RectangularShadow {
                                    z: -1
                                    anchors.fill: cardBg
                                    radius: cardBg.radius
                                    blur: 10
                                    color: Qt.rgba(0, 0, 0, 0.58)
                                }

                                Rectangle {
                                    id: cardBg
                                    anchors.fill: parent
                                    radius: Theme.cardItemRadius
                                    // High ink alpha prevents text bleed-through between overlapping cards.
                                    color: Theme.glassColor(
                                        delegateRoot.accentColor,
                                        delegateRoot.isPast ? 0.06 : (delegateRoot.isToday || delegateRoot.isHovered ? 0.18 : 0.11),
                                        0.90
                                    )

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: delegateRoot.isToday ? 24 : 12
                                        height: 2
                                        radius: 1
                                        color: delegateRoot.accentColor
                                        opacity: delegateRoot.isPast ? 0.15 : (delegateRoot.isToday ? 0.9 : 0.35)
                                    }
                                }
                                
                                ColumnLayout {
                                    id: dailyCol
                                    anchors.fill: parent
                                    anchors.topMargin: 8
                                    anchors.bottomMargin: 7
                                    anchors.leftMargin: 4
                                    anchors.rightMargin: 4
                                    spacing: 0
                                    opacity: (1.0 - delegateRoot.absDist * 0.45) * (delegateRoot.isPast ? 0.68 : 1.0)
                                    
                                    Text {
                                        text: modelData.day
                                        color: delegateRoot.isToday ? delegateRoot.accentColor : Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 3
                                        font.bold: true
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Text {
                                        text: modelData.date
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 4
                                        opacity: 0.55
                                        Layout.alignment: Qt.AlignHCenter
                                    }

                                    Text {
                                        text: modelData.icon
                                        color: delegateRoot.accentColor
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize + 4
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.topMargin: 4
                                        Layout.bottomMargin: 3
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 4

                                        Text {
                                            text: modelData.maxTemp + "°"
                                            color: Theme.textPrimary
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize - 2
                                            font.bold: true
                                        }
                                        Text {
                                            text: modelData.minTemp + "°"
                                            color: Theme.textPrimary
                                            opacity: 0.55
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize - 4
                                        }
                                    }

                                    Rectangle {
                                        id: tempTrack
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.topMargin: 4
                                        Layout.preferredWidth: 46
                                        Layout.preferredHeight: 3
                                        radius: 1.5
                                        color: Qt.rgba(1, 1, 1, 0.12)

                                        Rectangle {
                                            readonly property real span: Math.max(1, carousel.weekMaxTemp - carousel.weekMinTemp)
                                            readonly property real clampedStart: Math.max(0, Math.min(1, (modelData.minTemp - carousel.weekMinTemp) / span))
                                            readonly property real clampedEnd: Math.max(clampedStart, Math.min(1, (modelData.maxTemp - carousel.weekMinTemp) / span))
                                            readonly property real segW: Math.max(8, (clampedEnd - clampedStart) * tempTrack.width)

                                            x: Math.min(tempTrack.width - segW, Math.max(0, clampedStart * tempTrack.width))
                                            width: Math.min(tempTrack.width, segW)
                                            height: parent.height
                                            radius: parent.radius

                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: root.tempColor(modelData.minTemp) }
                                                GradientStop { position: 1.0; color: root.tempColor(modelData.maxTemp) }
                                            }
                                        }
                                    }
                                }
                            }
                            
                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: delegateRoot.isPast ? Qt.ArrowCursor : Qt.PointingHandCursor
                                preventStealing: false
                                onClicked: {
                                    if (index >= 2) {
                                        carousel.currentIndex = index
                                    }
                                }
                            }
                        }
                    }
                }
        }
    }
}
