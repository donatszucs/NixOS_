import QtQuick
import QtQuick.Layouts
import Quickshell.Io

import "../elements"
import "../services"

Rectangle {
    id: rbwPanel

    property real targetWidth: 600
    property real targetHeight: 400
    property bool expanded: false
    property string screenName: ""
    property int selectedIndex: -1
    property var allItems: []
    property var filteredItems: []

    readonly property var _searchInput: contentLoader.item ? contentLoader.item.searchInputItem : null
    readonly property var _resultsList: contentLoader.item ? contentLoader.item.resultsListItem : null

    focus: expanded
    color: "transparent"

    implicitHeight: expanded ? targetHeight : 0
    implicitWidth: targetWidth
    Behavior on implicitHeight {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }

    IpcHandler {
        target: "rbw-" + rbwPanel.screenName
        function toggle(): void {
            if (rbwPanel.expanded) {
                rbwPanel.closeMenu();
            } else if (!SharedState.vramSavingMode) {
                rbwPanel.openMenu();
            }
        }
    }

    // Item shape: { id, name, user }.
    Process {
        id: rbwLs
        command: ["rbw", "list", "--fields", "id,name,user"]
        stdout: SplitParser {
            onRead: line => {
                var l = line.trim();
                if (l === "") return;
                var parts = l.split("\t");
                var item = {
                    id:   parts[0] ? parts[0].trim() : "",
                    name: parts[1] ? parts[1].trim() : l,
                    user: parts[2] ? parts[2].trim() : ""
                };
                rbwPanel.allItems = rbwPanel.allItems.concat([item]);
            }
        }
        onExited: (code, _) => {
            if (code !== 0) return; // Non-zero exit indicates locked vault.
            rbwPanel.filteredItems = rbwPanel.allItems.slice();
            rbwPanel.expanded = true;
            rbwPanel.selectedIndex = rbwPanel.filteredItems.length > 0 ? 0 : -1;
            if (rbwPanel._resultsList) {
                rbwPanel._resultsList.currentIndex = rbwPanel.selectedIndex;
            }
            Qt.callLater(function() {
                if (rbwPanel.expanded && rbwPanel._searchInput) {
                    rbwPanel._searchInput.forceActiveFocus();
                }
            });
        }
    }

    // Close panel first so wtype targets the previous window.
    Timer {
        id: autofillTimer
        interval: 100
        repeat: false
        property string pendingItem: ""
        onTriggered: {
            autofillProc.itemId = pendingItem;
            autofillProc.running = true;
        }
    }

    Process {
        id: autofillProc
        property string itemId: ""
        command: ["bash", "-c", "pass=$(rbw get \"$0\") && sleep 0.1 && printf '%s' \"$pass\" | wtype -", itemId]
    }

    Keys.onPressed: event => {
        if (!expanded) return;
        if (event.key === Qt.Key_Down) {
            if (rbwPanel.filteredItems.length > 0) {
                if (rbwPanel.selectedIndex < rbwPanel.filteredItems.length - 1)
                    rbwPanel.selectedIndex++;
                else
                    rbwPanel.selectedIndex = 0;
                if (rbwPanel._resultsList) {
                    rbwPanel._resultsList.currentIndex = rbwPanel.selectedIndex;
                    rbwPanel._resultsList.positionViewAtIndex(rbwPanel.selectedIndex, ListView.Visible);
                }
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            if (rbwPanel.filteredItems.length > 0) {
                if (rbwPanel.selectedIndex > 0)
                    rbwPanel.selectedIndex--;
                else
                    rbwPanel.selectedIndex = rbwPanel.filteredItems.length - 1;
                if (rbwPanel._resultsList) {
                    rbwPanel._resultsList.currentIndex = rbwPanel.selectedIndex;
                    rbwPanel._resultsList.positionViewAtIndex(rbwPanel.selectedIndex, ListView.Visible);
                }
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (rbwPanel.selectedIndex >= 0 && rbwPanel.filteredItems.length > 0) {
                rbwPanel.executeAutofill(rbwPanel.filteredItems[rbwPanel.selectedIndex].id);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            rbwPanel.closeMenu();
            event.accepted = true;
        }
    }

    function openMenu() {
        rbwPanel.allItems = [];
        rbwPanel.filteredItems = [];
        if (rbwPanel._searchInput) {
            rbwPanel._searchInput.text = "";
        }
        rbwLs.running = true;
    }

    function closeMenu() {
        rbwPanel.expanded = false;
        rbwPanel.selectedIndex = -1;
        if (rbwPanel._searchInput) {
            rbwPanel._searchInput.text = "";
        }
    }

    function executeAutofill(itemId) {
        closeMenu();
        autofillTimer.pendingItem = itemId;
        autofillTimer.start();
    }

    RowLayout {
        id: mainLayout
        anchors.fill: parent
        spacing: 0

        InverseRadius {
            cornerPosition: "bottomRight"
            sideAxis: "vertical"
            sideLength: rbwPanel.targetHeight
            sideMaxLength: rbwPanel.targetHeight - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignBottom
            expandingV: rbwPanel.expanded
            expandingH: rbwPanel.expanded
        }

        Rectangle {
            id: containerRect
            implicitHeight: rbwPanel.implicitHeight
            Layout.fillWidth: true
            color: Qt.rgba(Theme.dark.base.r, Theme.dark.base.g, Theme.dark.base.b, Theme.moduleOpacity)
            topLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topRightRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            clip: true
            visible: rbwPanel.expanded || rbwPanel.implicitHeight > 0.5

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: rbwPanel.expanded || rbwPanel.implicitHeight > 0.5
                sourceComponent: rbwCardComponent
                onActiveChanged: {
                    if (!active) {
                        rbwPanel.allItems = [];
                        rbwPanel.filteredItems = [];
                    }
                }
            }
        }

        InverseRadius {
            cornerPosition: "bottomLeft"
            sideAxis: "vertical"
            sideLength: rbwPanel.targetHeight
            sideMaxLength: rbwPanel.targetHeight - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignBottom
            expandingV: rbwPanel.expanded
            expandingH: rbwPanel.expanded
        }
    }

    Component {
        id: rbwCardComponent

        BaseCard {
            id: mainCard
            shadowEnabled: false
            anchors.fill: parent
            anchors.margins: Theme.cardMargin
            hasHeader: true
            headerIcon: "󰌆"
            headerTitle: "Bitwarden"

            property alias searchInputItem: searchInput
            property alias resultsListItem: resultsList

            Component.onCompleted: {
                resultsList.currentIndex = rbwPanel.selectedIndex;
                if (rbwPanel.expanded) {
                    searchInput.forceActiveFocus();
                }
            }

            headerControls: [
                Rectangle {
                    implicitHeight: 20
                    implicitWidth: vaultCountText.implicitWidth + 10
                    radius: 10
                    color: Qt.rgba(Theme.statusBlue.r, Theme.statusBlue.g, Theme.statusBlue.b, 0.2)
                    visible: rbwPanel.allItems.length > 0
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        id: vaultCountText
                        anchors.centerIn: parent
                        text: rbwPanel.filteredItems.length + (rbwPanel.filteredItems.length === 1 ? " login" : " logins")
                        color: Theme.statusBlue
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize * 0.7
                        font.bold: true
                    }
                },

                HeaderButton {
                    icon: "󰅖"
                    iconSize: Theme.fontSize + 1
                    onClicked: rbwPanel.closeMenu()
                }
            ]

            ColumnLayout {
                id: cardBodyCol
                anchors {
                    top: mainCard.headerBar.bottom
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    margins: Theme.cardPadding
                }
                spacing: 8

                ListButton {
                    id: searchBox
                    Layout.fillWidth: true
                    implicitHeight: 42
                    clickable: false
                    hoverEnabled: false
                    icon: "󰍉"
                    iconSize: Theme.fontSize + 2
                    variant: searchInput.activeFocus ? "blue" : "light"
                    active: searchInput.activeFocus

                    content: TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search vault..."
                            color: Theme.textPrimary
                            opacity: 0.5
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            visible: !searchInput.text.length
                        }

                        onTextChanged: {
                            var q = text.toLowerCase();
                            rbwPanel.filteredItems = q.length === 0
                                ? rbwPanel.allItems.slice()
                                : rbwPanel.allItems.filter(i =>
                                    i.name.toLowerCase().includes(q) ||
                                    i.user.toLowerCase().includes(q)
                                );
                            rbwPanel.selectedIndex = rbwPanel.filteredItems.length > 0 ? 0 : -1;
                            resultsList.currentIndex = rbwPanel.selectedIndex;
                        }

                        Keys.forwardTo: [rbwPanel]
                    }

                    trailing: HeaderButton {
                        visible: searchInput.text.length > 0
                        icon: "󰅖"
                        iconSize: 13
                        implicitWidth: 22
                        implicitHeight: 22
                        onClicked: {
                            searchInput.text = "";
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                Item {
                    id: resultsContainer
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Item {
                        id: resultsClipWrapper
                        anchors.fill: parent
                        layer.enabled: resultsClipWrapper.visible && resultsClipWrapper.width > 1 && resultsClipWrapper.height > 1
                        layer.smooth: true
                        layer.effect: ShaderEffect {
                            fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                            property vector2d itemSize: Qt.vector2d(resultsClipWrapper.width, resultsClipWrapper.height)
                            property vector2d uvScale: Qt.vector2d(1.0, 1.0)
                            property real radius: Theme.cardItemRadius
                            property real brightness: 0.0
                            property real contrast: 0.0
                        }

                        ListView {
                            id: resultsList
                            anchors.fill: parent
                            clip: true
                            spacing: 5
                            model: rbwPanel.filteredItems

                            delegate: ListButton {
                                width: resultsList.width
                                implicitWidth: resultsList.width
                                height: Theme.listHeight
                                implicitHeight: Theme.listHeight

                                highlighted: index === rbwPanel.selectedIndex
                                hoverEnabled: false
                                icon: "󰌋"
                                iconSize: Theme.fontSize + 3
                                text: modelData.name
                                subtext: modelData.user !== "" ? modelData.user : "No username"
                                subtextOpacity: modelData.user !== "" ? 0.6 : 0.4
                                trailingIcon: "󰌑"
                                rightPadding: 12

                                onEntered: rbwPanel.selectedIndex = index
                                onClicked: rbwPanel.executeAutofill(modelData.id)
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: rbwPanel.filteredItems.length === 0 && !rbwLs.running
                        spacing: 8

                        Text {
                            text: "󰌆"
                            font.family: Theme.font
                            font.pixelSize: 32
                            color: Theme.textPrimary
                            opacity: 0.35
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: searchInput.text.length > 0 ? "No matching logins" : "Vault is empty"
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            color: Theme.textPrimary
                            opacity: 0.65
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                }
            }
        }
    }
}
