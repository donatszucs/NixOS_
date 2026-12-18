import QtQuick
import QtQuick.Layouts
import Quickshell

import "../elements"
import "../services"

ExpandableModule {
    id: connectionsModule
    property int currentPage: 0

    cardWidth: 280
    property int textMaxWidth: cardWidth - 40

    readonly property string netIcon:     SystemServices.netIcon
    readonly property string netName:     SystemServices.netName
    readonly property string netState:    SystemServices.netState
    readonly property color  netColor:    SystemServices.netColor

    readonly property var    btAdapter:   SystemServices.btAdapter
    readonly property bool   btPowered:   SystemServices.btPowered
    readonly property var    btDevices:   SystemServices.btDevices
    readonly property color  btColor:     SystemServices.btColor
    readonly property bool   btDevicesConnected: SystemServices.btDevicesConnected
    property bool showUnpairedDevices: false
    onBtPoweredChanged: {
        if (!btPowered) showUnpairedDevices = false;
    }

    function getBtDeviceIcon(iconName, isConnected, isBusy) {
        if (isBusy) return "󰑐";
        var ic = (iconName || "").toLowerCase();
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1 || ic.indexOf("audio") !== -1) return "󰋋";
        if (ic.indexOf("mouse") !== -1) return "󰍽";
        if (ic.indexOf("keyboard") !== -1) return "󰌌";
        if (ic.indexOf("gaming") !== -1 || ic.indexOf("gamepad") !== -1 || ic.indexOf("joystick") !== -1) return "󰊴";
        if (ic.indexOf("phone") !== -1) return "󰏲";
        if (ic.indexOf("computer") !== -1 || ic.indexOf("laptop") !== -1) return "󰌢";
        return isConnected ? "󰂱" : "󰂯";
    }

    function pairBtDevice(addr) {
        if (!addr) return;
        if (btAdapter) {
            try { btAdapter.pairable = true; } catch (e) {}
        }
        Quickshell.execDetached(["bash", "-c", "bluetoothctl pair " + addr + " && bluetoothctl trust " + addr + " && bluetoothctl connect " + addr]);
    }

    function cancelPairBtDevice(addr) {
        if (!addr) return;
        Quickshell.execDetached(["bash", "-c", "pkill -f 'bluetoothctl.*" + addr + "' || true"]);
    }

    function setBtDeviceTrust(dev, trusted) {
        if (!dev) return;
        var addr = typeof dev === "string" ? dev : (dev.address || "");
        if (typeof dev !== "string") {
            try { dev.trusted = trusted; } catch (e) {}
        }
        if (addr.length > 0) {
            Quickshell.execDetached(["bluetoothctl", trusted ? "trust" : "untrust", addr]);
        }
    }

    function trustBtDevice(dev)   { setBtDeviceTrust(dev, true); }
    function untrustBtDevice(dev) { setBtDeviceTrust(dev, false); }

    readonly property bool   phoneConnected:         SystemServices.phoneConnected
    readonly property bool   phonePaired:            SystemServices.phonePaired
    readonly property string phoneDeviceId:          SystemServices.phoneDeviceId
    readonly property string phoneName:              SystemServices.phoneName
    readonly property string phoneType:              SystemServices.phoneType
    readonly property string phoneProvider:          SystemServices.phoneProvider
    readonly property string phoneIp:                SystemServices.phoneIp
    readonly property bool   phoneBatteryAvailable:  SystemServices.phoneBatteryAvailable
    readonly property int    phoneBatteryPercent:    SystemServices.phoneBatteryPercent
    readonly property bool   phoneCharging:          SystemServices.phoneCharging
    readonly property int    phoneSignalStrength:    SystemServices.phoneSignalStrength
    readonly property string phoneNetworkType:       SystemServices.phoneNetworkType
    readonly property bool   phonePollingActive:     SystemServices.phonePollingActive
    readonly property string phoneActionStatus:      SystemServices.phoneActionStatus
    readonly property string phoneBatteryPercentLabel: SystemServices.phoneBatteryPercentLabel

    function getPhoneSignalIcon(strength) {
        if (strength >= 4) return "󰢿";
        if (strength === 3) return "󰢾";
        if (strength === 2) return "󰢽";
        if (strength === 1) return "󰢼";
        return "󰤯";
    }

    readonly property bool   mouseBatteryAvailable:  SystemServices.mouseBatteryAvailable
    readonly property int    mouseBatteryPercent:    SystemServices.mouseBatteryPercent
    readonly property string mouseBatteryLabel:      SystemServices.mouseBatteryLabel
    readonly property string mouseBatteryState:      SystemServices.mouseBatteryState
    readonly property string mouseBatteryPercentLabel: SystemServices.mouseBatteryPercentLabel
    readonly property string mouseStatus:            SystemServices.mouseStatus
    readonly property bool   mouseCharging:          SystemServices.mouseCharging
    readonly property bool   mousePollingActive:     SystemServices.mousePollingActive

    property int statusColumnWidth: 60

    readonly property string btIcon: SystemServices.btIcon
    pillPercent: 0
    pillVariant: "neutral"
    expandedPillLabel: "Connections"

    readonly property int pillInsetH: 5

    readonly property bool phoneBatteryVisible: connectionsModule.phoneConnected
                                             && connectionsModule.phoneBatteryAvailable
                                             && connectionsModule.phoneBatteryPercent >= 0

    readonly property int collapsedInnerPaddingLeft: 10
    readonly property int collapsedInnerPaddingRight: phoneBatteryVisible ? 5 : collapsedInnerPaddingLeft
    readonly property int collapsedSpacing: 10

    readonly property int collapsedPaddingLeft: pillInsetH + collapsedInnerPaddingLeft
    readonly property int collapsedPaddingRight: pillInsetH + collapsedInnerPaddingRight

    naturalWidth: Math.max(Theme.moduleHeight, Math.round(labelRow.implicitWidth + collapsedPaddingLeft + collapsedPaddingRight))
    dropdownAlignment: "center"
    leftCornerStyle: "side"
    rightCornerStyle: "side"
    lockInverseRadiusWhenOpen: true

    wheelScrollEnabled: true
    onWheelStep: (direction) => {
        connectionsModule.currentPage = 1 - connectionsModule.currentPage
    }

    pillContent: Row {
        id: labelRow
        anchors.left: parent.left
        anchors.leftMargin: connectionsModule.collapsedInnerPaddingLeft
        anchors.verticalCenter: parent.verticalCenter
        height: implicitHeight
        spacing: connectionsModule.collapsedSpacing

        Behavior on anchors.leftMargin {
            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }

        Text {
            id: netIconText
            text: connectionsModule.netIcon
            color: connectionsModule.netColor
            font.family: Theme.font
            font.pixelSize: Theme.fontSize + 1
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            id: btIconText
            text: connectionsModule.btIcon
            color: connectionsModule.btColor
            font.family: Theme.font
            font.pixelSize: Theme.fontSize + 1
            anchors.verticalCenter: parent.verticalCenter
        }

        Item {
            id: phoneCollapsedItem
            visible: connectionsModule.phoneBatteryVisible
            width: visible ? phoneBatteryBadge.implicitWidth : 0
            height: phoneBatteryBadge.implicitHeight
            anchors.verticalCenter: parent.verticalCenter

            BatteryBadge {
                id: phoneBatteryBadge
                anchors.centerIn: parent
                badgeHeight: 18
                percent: connectionsModule.phoneBatteryPercent
                charging: connectionsModule.phoneCharging
                useStatusColors: false
                clickable: false
            }
        }
    }

    dropdownComponent: Component {
        ColumnLayout {
            spacing: Theme.cardMargin

            Rectangle {
            id: pageSwitcher
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                implicitHeight: 38
                radius: implicitHeight / 2
                color: Qt.rgba(0, 0, 0, 0.28)
                clip: true

                Rectangle {
                    id: pillThumb
                    x: connectionsModule.currentPage === 0 ? 3 : (parent.width / 2)
                    y: 3
                    width: (parent.width - 6) / 2
                    height: parent.height - 6
                    radius: height / 2
                    color: Qt.rgba(Theme.divider.r, Theme.divider.g, Theme.divider.b, 0.22)
                    border.width: 2
                    border.color: Qt.rgba(Theme.divider.r, Theme.divider.g, Theme.divider.b, 0.45)

                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.horizontalDuration
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Row {
                    anchors.fill: parent

                    Item {
                        width: parent.width / 2
                        height: parent.height

                        HoverHandler {
                            id: tab0Hover
                            cursorShape: Qt.PointingHandCursor
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            opacity: connectionsModule.currentPage === 0 ? 1.0 : (tab0Hover.hovered ? 0.8 : 0.45)
                            Behavior on opacity { NumberAnimation { duration: 50 } }

                            Text {
                                text: "󰤨"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 1
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Network"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                font.bold: connectionsModule.currentPage === 0
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: connectionsModule.currentPage = 0
                        }
                    }

                    Item {
                        width: parent.width / 2
                        height: parent.height

                        HoverHandler {
                            id: tab1Hover
                            cursorShape: Qt.PointingHandCursor
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            opacity: connectionsModule.currentPage === 1 ? 1.0 : (tab1Hover.hovered ? 0.8 : 0.45)
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            Text {
                                text: "󰍽"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 1
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Devices"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                font.bold: connectionsModule.currentPage === 1
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: connectionsModule.currentPage = 1
                        }
                    }
                }
            }

            BaseCard {
                id: netModule
                visible: connectionsModule.contentVisible && connectionsModule.currentPage === 0
                Layout.fillWidth: true
                implicitWidth: connectionsModule.cardWidth
                implicitHeight: headerBar.height + netContentCol.implicitHeight + 20
                hasHeader: true

                headerContent: [
                    HeaderButton {
                        id: netStatusIcon
                        icon: connectionsModule.netIcon
                        iconColor: connectionsModule.netColor
                        iconSize: Theme.fontSize + 2
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: SystemServices.openNetworkSettings()
                    },

                    Text {
                        id: netTitle
                        text: "Network"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        font.bold: true
                        anchors.centerIn: parent
                    }
                ]

                ColumnLayout {
                    id: netContentCol
                    anchors {
                        top: netModule.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: 15
                        topMargin: 10
                    }
                    spacing: 4

                    HoverMarqueeText {
                        text: connectionsModule.netName
                        textMaxWidth: connectionsModule.cardWidth - 30
                        Layout.fillWidth: true
                    }

                    Text {
                        text: connectionsModule.netState
                        color: Theme.textPrimary
                        opacity: 0.7
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize * 0.9
                    }
                }
            }
                            
            BaseCard {
                id: btModule
                visible: connectionsModule.contentVisible && connectionsModule.currentPage === 0
                Layout.fillWidth: true
                implicitWidth: connectionsModule.cardWidth
                implicitHeight: headerBar.height + btInfoCol.implicitHeight + 20
                hasHeader: true

                headerContent: [
                    HeaderButton {
                        id: btStatusIcon
                        icon: connectionsModule.btIcon
                        iconColor: connectionsModule.btColor
                        iconSize: Theme.fontSize + 2
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: SystemServices.openBluetoothSettings()
                    },

                    Text {
                        id: btTitle
                        text: "Bluetooth"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        font.bold: true
                        anchors.centerIn: parent
                    },

                    Rectangle {
                        id: btSwitch
                        width: 34
                        height: 22
                        radius: height / 2
                        color: connectionsModule.btColor
                        border.color: connectionsModule.btColor
                        border.width: 1
                        anchors.right: parent.right
                        anchors.rightMargin: 15
                        anchors.verticalCenter: parent.verticalCenter

                        property bool on: connectionsModule.btPowered

                        Rectangle {
                            id: handle
                            width: parent.height - 6
                            height: parent.height - 6
                            y: 3
                            x: btSwitch.on ? parent.width - width - 3 : 3
                            radius: height / 2
                            color: "white"
                            smooth: true
                            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.InOutCubic } }
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (connectionsModule.btAdapter) connectionsModule.btAdapter.enabled = !connectionsModule.btAdapter.enabled
                            }
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                ]

                ColumnLayout {
                    id: btInfoCol
                    anchors {
                        top: btModule.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: Theme.cardPadding
                        topMargin: Theme.cardPadding
                    }
                    spacing: 5

                    ModuleButton {
                        id: toggleUnpairedBtn
                        variant: "light"
                        visible: connectionsModule.btPowered
                        label: connectionsModule.showUnpairedDevices 
                            ? (connectionsModule.btAdapter && connectionsModule.btAdapter.discovering ? "󰑐 Scanning..." : " Hide Unpaired") 
                            : " Scan & Pair Devices"
                        implicitHeight: 26
                        textFont: Theme.fontSize * 0.8
                        Layout.alignment: Qt.AlignHCenter
                        Layout.bottomMargin: 5
                        radius: Theme.cardButtonRadius
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            connectionsModule.showUnpairedDevices = !connectionsModule.showUnpairedDevices;
                            if (connectionsModule.btAdapter) {
                                connectionsModule.btAdapter.discovering = connectionsModule.showUnpairedDevices;
                                if (connectionsModule.showUnpairedDevices) {
                                    try { connectionsModule.btAdapter.pairable = true; } catch (e) {}
                                }
                            }
                        }
                    }

                    Repeater {
                        id: pairedDeviceRepeater
                        model: connectionsModule.btPowered && connectionsModule.btDevices ? connectionsModule.btDevices : []
                        delegate: ListButton {
                            id: pairedDeviceBtn
                            required property var modelData

                            visible: modelData && modelData.paired

                            readonly property bool isConnected: modelData && (modelData.connected === true || modelData.state === 1)
                            readonly property bool isConnecting: modelData && (modelData.state === 3)
                            readonly property bool isDisconnecting: modelData && (modelData.state === 2)
                            readonly property bool isBusy: isConnecting || isDisconnecting

                            readonly property string statusText: {
                                if (!modelData) return "";
                                if (isConnecting) return "Connecting...";
                                if (isDisconnecting) return "Disconnecting...";
                                if (isConnected) return "Connected";
                                return "Paired";
                            }

                            readonly property color statusColor: {
                                if (isConnecting) return Theme.statusBlue;
                                if (isDisconnecting) return Theme.statusDisabled;
                                if (isConnected) return Theme.statusGreen;
                                return Theme.statusDisabled;
                            }

                            Layout.fillWidth: true
                            implicitHeight: 46
                            icon: connectionsModule.getBtDeviceIcon(modelData.icon, isConnected, isBusy)
                            iconSize: Theme.fontSize + 3
                            iconSpinning: isBusy
                            variant: (isConnected || isBusy) ? "blue" : "light"
                            active: isConnected || isBusy
                            cursorShape: isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                            rightPadding: 8

                            function doConnect() {
                                connectionsModule.trustBtDevice(modelData);
                                if (typeof modelData.connect === "function") modelData.connect();
                                else modelData.connected = true;
                            }

                            function doDisconnect() {
                                if (typeof modelData.disconnect === "function") modelData.disconnect();
                                else modelData.connected = false;
                            }

                            function doForget() {
                                connectionsModule.untrustBtDevice(modelData);
                                if (typeof modelData.forget === "function") modelData.forget();
                            }

                            Component.onCompleted: {
                                if (modelData && modelData.paired && !modelData.trusted) {
                                    connectionsModule.trustBtDevice(modelData);
                                }
                            }

                            Connections {
                                target: modelData
                                function onPairedChanged() {
                                    if (modelData && modelData.paired && !modelData.trusted) {
                                        connectionsModule.trustBtDevice(modelData);
                                    }
                                }
                            }

                            onClicked: {
                                if (isBusy) return;
                                if (isConnected) doDisconnect();
                                else doConnect();
                            }

                            content: ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                HoverMarqueeText {
                                    text: modelData.name || modelData.deviceName || "Unknown Device"
                                    textMaxWidth: connectionsModule.cardWidth - pairedDeviceBtn.trailingWidth - 92
                                    textColor: pairedDeviceBtn.primaryTextColor
                                    forceHovered: pairedDeviceBtn.hovered
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: statusText
                                    color: statusColor
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize * 0.75
                                    font.bold: isConnected || isBusy
                                }
                            }

                            trailing: [
                                BatteryBadge {
                                    id: pairedDeviceBatteryBtn
                                    visible: modelData.batteryAvailable
                                    badgeHeight: 20
                                    percent: Math.round(modelData.battery * 100)
                                    clickable: false
                                },

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: forgetHover.hovered ? Qt.rgba(1, 0.3, 0.3, 0.3) : Qt.rgba(1, 1, 1, 0.1)
                                    visible: pairedDeviceBtn.hovered && !isBusy

                                    HoverHandler { id: forgetHover }

                                    Text {
                                        anchors.centerIn: parent
                                        text: ""
                                        color: forgetHover.hovered ? Theme.statusRed : Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: doForget()
                                    }
                                }
                            ]
                        }
                    }

                    Text {
                        visible: connectionsModule.btPowered && connectionsModule.showUnpairedDevices
                        text: "Available Devices"
                        color: Theme.textPrimary
                        opacity: 0.5
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize * 0.75
                        font.bold: true
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        Layout.leftMargin: 4
                    }

                    Repeater {
                        id: unpairedDeviceRepeater
                        model: connectionsModule.btPowered && connectionsModule.btDevices ? connectionsModule.btDevices : []
                        delegate: ListButton {
                            id: unpairedDeviceBtn
                            required property var modelData

                            visible: connectionsModule.showUnpairedDevices && modelData && !modelData.paired

                            readonly property bool isPairing: modelData && (modelData.pairing === true)
                            readonly property bool isConnecting: modelData && (modelData.state === 3)
                            readonly property bool isBusy: isPairing || isConnecting

                            readonly property string statusText: {
                                if (!modelData) return "";
                                if (isPairing) return "Pairing...";
                                if (isConnecting) return "Connecting...";
                                return "Ready to pair";
                            }

                            Layout.fillWidth: true
                            implicitHeight: 46
                            opacity: isBusy ? 1.0 : 0.85
                            icon: connectionsModule.getBtDeviceIcon(modelData.icon, false, isBusy)
                            iconSize: Theme.fontSize + 3
                            iconSpinning: isBusy
                            variant: isBusy ? "blue" : "light"
                            active: isBusy
                            cursorShape: isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                            rightPadding: 8

                            function doPair() {
                                if (isBusy) return;
                                if (connectionsModule.btAdapter) {
                                    try { connectionsModule.btAdapter.pairable = true; } catch (e) {}
                                }
                                if (typeof modelData.pair === "function") {
                                    try { modelData.pair(); } catch (e) {}
                                }
                                if (modelData && modelData.address) {
                                    connectionsModule.pairBtDevice(modelData.address);
                                }
                            }

                            function doCancelPair() {
                                if (typeof modelData.cancelPair === "function") {
                                    try { modelData.cancelPair(); } catch (e) {}
                                }
                                if (modelData && modelData.address) {
                                    connectionsModule.cancelPairBtDevice(modelData.address);
                                }
                            }

                            function doConnect() {
                                if (typeof modelData.connect === "function") modelData.connect();
                                else modelData.connected = true;
                            }

                            // Auto-trust and auto-connect after pairing succeeds.
                            Connections {
                                target: modelData
                                function onPairedChanged() {
                                    if (modelData && modelData.paired) {
                                        connectionsModule.trustBtDevice(modelData);
                                        if (!modelData.connected) {
                                            doConnect();
                                        }
                                    }
                                }
                            }

                            onClicked: {
                                if (!isBusy) doPair();
                            }

                            content: ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                HoverMarqueeText {
                                    text: modelData.name || modelData.deviceName || modelData.address || "Unknown Device"
                                    textMaxWidth: connectionsModule.cardWidth - unpairedDeviceBtn.trailingWidth - 92
                                    textColor: unpairedDeviceBtn.primaryTextColor
                                    forceHovered: unpairedDeviceBtn.hovered
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: statusText
                                    color: isBusy ? Theme.statusBlue : Theme.statusDisabled
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize * 0.75
                                    font.bold: isBusy
                                }
                            }

                            trailing: Rectangle {
                                id: pairActionBtn
                                implicitHeight: 22
                                implicitWidth: isPairing ? 56 : 48
                                radius: Theme.innerElementRadius
                                color: isPairing ? Qt.rgba(Theme.statusRed.r, Theme.statusRed.g, Theme.statusRed.b, 0.25)
                                                 : (pairActionHover.hovered ? Qt.rgba(Theme.statusBlue.r, Theme.statusBlue.g, Theme.statusBlue.b, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1
                                border.color: isPairing ? Theme.statusRed : (pairActionHover.hovered ? Theme.statusBlue : Theme.divider)

                                HoverHandler { id: pairActionHover }

                                Text {
                                    anchors.centerIn: parent
                                    text: isPairing ? "Cancel" : "Pair"
                                    color: isPairing ? Theme.statusRed : (pairActionHover.hovered ? Theme.statusBlue : Theme.textPrimary)
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize * 0.75
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        mouse.accepted = true;
                                        if (isPairing) doCancelPair();
                                        else doPair();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: !connectionsModule.btPowered || pairedDeviceRepeater.count === 0
                        text: connectionsModule.btPowered ? "No devices" : "disabled"
                        color: !connectionsModule.btPowered ? Theme.statusDisabled : Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: connectionsModule.btPowered
                        font.italic: !connectionsModule.btPowered
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        Layout.topMargin: 5
                        Layout.bottomMargin: 5
                    }
                }
            }

            BaseCard {
                id: phoneModule
                visible: connectionsModule.contentVisible && connectionsModule.currentPage === 1
                Layout.fillWidth: true
                implicitWidth: connectionsModule.cardWidth
                implicitHeight: headerBar.height + phoneContentCol.implicitHeight + 20
                hasHeader: true

                headerContent: [

                    Text {
                        id: phoneHeaderTitle
                        text: "Phone"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        font.bold: true
                        anchors.centerIn: parent
                    },

                    HeaderButton {
                        id: phoneSettingsBtn
                        icon: "󰒓"
                        iconSize: Theme.fontSize + 1
                        anchors.right: parent.right
                        anchors.rightMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: SystemServices.triggerPhoneApp()
                    }
                ]

                ColumnLayout {
                    id: phoneContentCol
                    anchors {
                        top: phoneModule.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: 14
                        topMargin: 12
                    }
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            id: bigPhoneFrame
                            implicitWidth: 62
                            implicitHeight: 82
                            Layout.alignment: Qt.AlignVCenter
                            radius: Theme.cardItemRadius
                            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.45)
                            border.width: 1.5
                            border.color: connectionsModule.phoneCharging
                                ? Theme.statusGreen
                                : (connectionsModule.phoneConnected ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06))

                            Behavior on border.color {
                                ColorAnimation { duration: 250 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "󰀄"
                                color: connectionsModule.phoneConnected
                                    ? Theme.palettePaper
                                    : Theme.statusDisabled
                                opacity: connectionsModule.phoneConnected ? 1.0 : 0.35
                                font.family: Theme.font
                                font.pixelSize: 44
                            }

                            Rectangle {
                                visible: connectionsModule.phoneConnected && connectionsModule.phoneCharging
                                width: 16
                                height: 16
                                radius: 8
                                color: Theme.statusGreen
                                anchors {
                                    top: parent.top
                                    right: parent.right
                                    margins: 5
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󱐋"
                                    color: Theme.paletteInk
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: connectionsModule.phoneConnected && !connectionsModule.phoneCharging
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.statusGreen
                                anchors {
                                    bottom: parent.bottom
                                    right: parent.right
                                    margins: 5
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemServices.triggerPhoneApp()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            Text {
                                text: connectionsModule.phoneConnected ? connectionsModule.phoneName : "Phone Disconnected"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 2
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 5
                                Layout.fillWidth: true

                                Text {
                                    text: connectionsModule.phoneConnected
                                        ? ((connectionsModule.phoneIp !== "" ? connectionsModule.phoneIp : "LAN Connected"))
                                        : "Not reachable"
                                    color: Theme.textPrimary
                                    opacity: 0.7
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize * 0.78
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                RowLayout {
                                    spacing: 3
                                    visible: connectionsModule.phoneConnected && connectionsModule.phoneSignalStrength >= 0

                                    Text {
                                        text: connectionsModule.getPhoneSignalIcon(connectionsModule.phoneSignalStrength)
                                        color: Theme.palettePaper
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize * 0.82
                                    }

                                    Text {
                                        text: connectionsModule.phoneSignalStrength + "/4"
                                        color: Theme.textPrimary
                                        opacity: 0.65
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize * 0.72
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                visible: connectionsModule.phoneConnected && connectionsModule.phoneBatteryAvailable

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: connectionsModule.phoneCharging
                                            ? "󱐋 Charging"
                                            : (Theme.batteryIcon(connectionsModule.phoneBatteryPercent, false) + " Battery")
                                        color: connectionsModule.phoneCharging ? Theme.statusGreen : Theme.textPrimary
                                        opacity: connectionsModule.phoneCharging ? 1.0 : 0.85
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize * 0.76
                                        font.bold: connectionsModule.phoneCharging
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: connectionsModule.phoneBatteryPercent + "%"
                                        color: connectionsModule.phoneCharging 
                                            ? Theme.statusGreen 
                                            : (connectionsModule.phoneBatteryPercent > 20 ? Theme.textPrimary : Theme.statusRed)
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize * 0.76
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 5
                                    radius: 2.5
                                    color: Qt.rgba(1, 1, 1, 0.12)
                                    clip: true

                                    Rectangle {
                                        height: parent.height
                                        width: Math.max(0, Math.min(parent.width, parent.width * (connectionsModule.phoneBatteryPercent / 100.0)))
                                        radius: 2.5
                                        color: connectionsModule.phoneCharging 
                                            ? Theme.statusGreen 
                                            : (connectionsModule.phoneBatteryPercent > 20 ? Theme.statusGreen : Theme.statusRed)
                                        Behavior on width {
                                            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: connectionsModule.phoneActionStatus !== ""
                        text: connectionsModule.phoneActionStatus
                        color: Theme.statusGreen
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize * 0.72
                        font.bold: true
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: connectionsModule.phoneConnected

                        ModuleButton {
                            Layout.fillWidth: true
                            variant: "neutral"
                            label: "󰂚 Ring"
                            textFont: Theme.fontSize * 0.75
                            implicitHeight: 26
                            cursorShape: Qt.PointingHandCursor
                            radius: Theme.cardButtonRadius
                            onClicked: connectionsModule.triggerRing()
                        }

                        ModuleButton {
                            Layout.fillWidth: true
                            variant: "neutral"
                            label: "󰉋 Files"
                            textFont: Theme.fontSize * 0.75
                            implicitHeight: 26
                            cursorShape: Qt.PointingHandCursor
                            radius: Theme.cardButtonRadius
                            onClicked: connectionsModule.triggerBrowse()
                        }

                        ModuleButton {
                            Layout.fillWidth: true
                            variant: "neutral"
                            label: "󰅟 Ping"
                            textFont: Theme.fontSize * 0.75
                            implicitHeight: 26
                            cursorShape: Qt.PointingHandCursor
                            radius: Theme.cardButtonRadius
                            onClicked: connectionsModule.triggerPing()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: !connectionsModule.phoneConnected

                        Text {
                            text: "Phone not reachable"
                            color: Theme.statusDisabled
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize * 0.85
                            font.italic: true
                            horizontalAlignment: Text.AlignHCenter
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ModuleButton {
                                Layout.fillWidth: true
                                variant: "neutral"
                                label: "󰑐 Scan / Refresh"
                                textFont: Theme.fontSize * 0.75
                                implicitHeight: 26
                                cursorShape: Qt.PointingHandCursor
                                radius: Theme.cardButtonRadius
                                onClicked: connectionsModule.triggerPhonePoll()
                            }

                            ModuleButton {
                                Layout.fillWidth: true
                                variant: "neutral"
                                label: "󰒓 KDE Connect"
                                textFont: Theme.fontSize * 0.75
                                implicitHeight: 26
                                cursorShape: Qt.PointingHandCursor
                                radius: Theme.cardButtonRadius
                                onClicked: SystemServices.triggerPhoneApp()
                            }
                        }
                    }
                }
            }

            BaseCard {
                id: mouseModule
                visible: connectionsModule.contentVisible && connectionsModule.currentPage === 1
                Layout.fillWidth: true
                implicitWidth: connectionsModule.cardWidth
                implicitHeight: headerBar.height + mouseContentCol.implicitHeight + 20
                hasHeader: true

                headerContent: [
                    HeaderButton {
                        id: mouseIcon
                        icon: "󰍽"
                        iconColor: connectionsModule.mouseBatteryAvailable ? Theme.palettePaper : Theme.statusDisabled
                        iconSize: Theme.fontSize + 2
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: connectionsModule.mousePollingActive ? 0.35 : 1.0

                        Behavior on opacity {
                            NumberAnimation { duration: 150 }
                        }

                        onClicked: connectionsModule.triggerMousePoll()
                    },

                    Text {
                        id: mouseTitle
                        text: "Mouse"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        font.bold: true
                        anchors.centerIn: parent
                    },

                    BatteryBadge {
                        id: mouseBatteryBtn
                        visible: connectionsModule.mouseBatteryAvailable
                        anchors.right: parent.right
                        anchors.rightMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        badgeHeight: 22
                        percent: connectionsModule.mouseBatteryPercent
                        charging: connectionsModule.mouseCharging
                        onClicked: connectionsModule.triggerMousePoll()
                    }
                ]

                ColumnLayout {
                    id: mouseContentCol
                    anchors {
                        top: mouseModule.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: 15
                        topMargin: 10
                    }
                    spacing: 4

                    HoverMarqueeText {
                        text: connectionsModule.mouseBatteryLabel
                        textMaxWidth: connectionsModule.cardWidth - 30
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        spacing: 6
                        Layout.fillWidth: true

                        Rectangle {
                            width: 7
                            height: 7
                            radius: 3.5
                            color: connectionsModule.mouseCharging
                                ? Theme.statusGreen
                                : (connectionsModule.mouseStatus === "connected"
                                    ? Theme.statusGreen
                                    : (connectionsModule.mouseStatus === "idle"
                                        ? Theme.statusYellow
                                        : (connectionsModule.mouseStatus === "off"
                                            ? Theme.statusYellow
                                            : Theme.statusDisabled)))
                        }

                        Text {
                            color: Theme.textPrimary
                            opacity: 0.85
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize * 0.85
                            text: {
                                if (connectionsModule.mousePollingActive) {
                                    return "Polling..."
                                } else if (connectionsModule.mouseCharging) {
                                    return "Charging"
                                } else if (connectionsModule.mouseStatus === "connected") {
                                    return "Active"
                                } else if (connectionsModule.mouseStatus === "idle") {
                                    return "Idle (Standby)"
                                } else if (connectionsModule.mouseStatus === "off") {
                                    return "Dongle Connected (Mouse Off)"
                                } else {
                                    return "Dongle Disconnected"
                                }
                            }
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            color: Theme.textPrimary
                            opacity: 0.5
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize * 0.75
                            text: connectionsModule.mouseBatteryState
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    function triggerMousePoll() { SystemServices.triggerMousePoll() }
    function triggerRing()      { SystemServices.triggerRing() }
    function triggerBrowse()    { SystemServices.triggerBrowse() }
    function triggerPing()      { SystemServices.triggerPing() }
    function triggerPhonePoll() { SystemServices.triggerPhonePoll() }
}
