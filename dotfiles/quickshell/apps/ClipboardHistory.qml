import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import "../elements"

Rectangle {
    id: clipboardPanel
    
    property real targetWidth: 400
    property real targetHeight: 810
    property bool expanded: false
    property int selectedIndex: -1
    property var _pendingItems: []
    property var allItems: []
    property var filteredItems: []
    focus: expanded
    property string screenName: ""

    color: "transparent"
    clip: true

    onExpandedChanged: {
        if (expanded) {
            Qt.callLater(function() {
                if (clipboardPanel.expanded && typeof searchInput !== "undefined" && searchInput) {
                    searchInput.forceActiveFocus();
                }
            });
        } else {
            clipboardPanel.selectedIndex = -1;
            if (typeof searchInput !== "undefined" && searchInput) {
                searchInput.text = "";
            }
            if (typeof clearAllBtn !== "undefined" && clearAllBtn) {
                clearAllBtn.confirming = false;
            }
        }
    }

    // Animate width for side sliding!
    implicitWidth: expanded ? targetWidth : 0
    Behavior on implicitWidth { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint } }
    implicitHeight: targetHeight + targetHeight / 8

    // Process to fetch cliphist list
    Process {
        id: fetchCliphist
        command: ["bash", "-c", "cliphist list"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() !== "") {
                    // line format: "ID\tDATA" or "ID  DATA"
                    var tabIndex = line.indexOf("\t");
                    if (tabIndex === -1) tabIndex = line.indexOf("  ");
                    var content = line.substring(tabIndex + 1).trim();
                    var idStr = line.substring(0, tabIndex).trim();
                    var isImage = content.startsWith("[[ binary data") && (content.includes("png") || content.includes("jpg") || content.includes("jpeg") || content.includes("webp"));
                    clipboardPanel._pendingItems.push({
                        "clipLine": line,
                        "clipContent": content,
                        "clipId": idStr,
                        "isImage": isImage,
                        "searchText": content.toLowerCase()
                    });
                }
            }
        }
        onExited: {
            clipboardPanel.allItems = clipboardPanel._pendingItems;
            clipboardPanel._pendingItems = [];
            clipboardPanel.applyFilter(0);
            clipboardPanel.expanded = true;
            searchInput.forceActiveFocus();
            Qt.callLater(function() {
                if (clipboardPanel.expanded) {
                    searchInput.forceActiveFocus();
                }
            });
        }
    }

    // Process to decode and copy
    Timer {
        id: applyCliphistTimer
        interval: Theme.horizontalDuration * 1.5
        repeat: false
        onTriggered: {
            clipboardPanel.closeMenu();
            applyCliphist.running = true;
        }
    }
    Process {
        id: applyCliphist
        property string targetLine: ""
        command: ["bash", "-c", "printf '%s\\n' \"$0\" | cliphist decode | wl-copy && sleep 0.1 && wtype -M ctrl -k v -m ctrl", targetLine]
    }

    // ── Public API ────────────────────────────────────────────────────────
    function applyFilter(preferredIndex) {
        var query = (typeof searchInput !== "undefined" && searchInput) ? searchInput.text : "";
        var terms = query.toLowerCase().trim().split(/\s+/).filter(function(t) { return t.length > 0; });

        if (terms.length === 0) {
            clipboardPanel.filteredItems = clipboardPanel.allItems.slice();
        } else {
            clipboardPanel.filteredItems = clipboardPanel.allItems.filter(function(item) {
                for (var i = 0; i < terms.length; ++i) {
                    if (item.searchText.indexOf(terms[i]) === -1) {
                        return false;
                    }
                }
                return true;
            });
        }

        if (clipboardPanel.filteredItems.length === 0) {
            clipboardPanel.selectedIndex = -1;
        } else {
            var idx = typeof preferredIndex === "number" ? preferredIndex : 0;
            clipboardPanel.selectedIndex = Math.max(0, Math.min(idx, clipboardPanel.filteredItems.length - 1));
        }
        list.currentIndex = clipboardPanel.selectedIndex;
        if (clipboardPanel.selectedIndex === 0 && clipboardPanel.filteredItems.length > 0) {
            list.positionViewAtBeginning();
        }
    }

    function openMenu() {
        fetchCliphist.running = false;
        clipboardPanel._pendingItems = [];
        clipboardPanel.allItems = [];
        clipboardPanel.filteredItems = [];
        clipboardPanel.selectedIndex = -1;
        if (typeof searchInput !== "undefined" && searchInput) {
            searchInput.text = "";
        }
        fetchCliphist.running = true;
    }

    function closeMenu() {
        fetchCliphist.running = false;
        clipboardPanel.expanded = false;
        clipboardPanel.selectedIndex = -1;
        if (typeof searchInput !== "undefined" && searchInput) {
            searchInput.text = "";
        }
        if (typeof clearAllBtn !== "undefined" && clearAllBtn) {
            clearAllBtn.confirming = false;
        }
    }

    function deleteEntry(line, idStr) {
        var prevIndex = clipboardPanel.selectedIndex;
        var nextItems = clipboardPanel.allItems.slice();
        for (var i = 0; i < nextItems.length; ++i) {
            if (nextItems[i].clipLine === line) {
                nextItems.splice(i, 1);
                break;
            }
        }
        clipboardPanel.allItems = nextItems;
        clipboardPanel.applyFilter(prevIndex);

        Quickshell.execDetached([
            "bash", "-c",
            "printf '%s\\n' \"$0\" | cliphist delete; if [ -n \"$1\" ]; then rm -f \"/tmp/qs-cliphist/img-$1.png\"; fi",
            line,
            idStr ? idStr : ""
        ]);

        if (clipboardPanel.expanded && typeof searchInput !== "undefined" && searchInput) {
            searchInput.forceActiveFocus();
        }
    }

    function wipeAll() {
        clipboardPanel._pendingItems = [];
        clipboardPanel.allItems = [];
        clipboardPanel.filteredItems = [];
        clipboardPanel.selectedIndex = -1;
        list.currentIndex = -1;
        if (typeof searchInput !== "undefined" && searchInput) {
            searchInput.text = "";
        }
        Quickshell.execDetached([
            "bash", "-c",
            "cliphist wipe && rm -rf /tmp/qs-cliphist/*"
        ]);
    }

    // IPC Trigger for Super+V
    IpcHandler {
        target: "cliphist-" + clipboardPanel.screenName
        function toggle(): void {
            if (clipboardPanel.expanded) {
                clipboardPanel.closeMenu();
            } else if (!SharedState.vramSavingMode) {
                clipboardPanel.openMenu();
            }
        }
    }

    Keys.onPressed: event => {
        if (!expanded) return;

        if (event.key === Qt.Key_Escape) {
            clipboardPanel.closeMenu();
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            searchInput.forceActiveFocus();
            searchInput.selectAll();
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Down) {
            if (clipboardPanel.filteredItems.length > 0) {
                if (clipboardPanel.selectedIndex < clipboardPanel.filteredItems.length - 1) clipboardPanel.selectedIndex++;
                else clipboardPanel.selectedIndex = 0;
                list.currentIndex = clipboardPanel.selectedIndex;
                list.positionViewAtIndex(clipboardPanel.selectedIndex, ListView.Visible);
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Up) {
            if (clipboardPanel.filteredItems.length > 0) {
                if (clipboardPanel.selectedIndex > 0) clipboardPanel.selectedIndex--;
                else clipboardPanel.selectedIndex = clipboardPanel.filteredItems.length - 1;
                list.currentIndex = clipboardPanel.selectedIndex;
                list.positionViewAtIndex(clipboardPanel.selectedIndex, ListView.Visible);
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (clipboardPanel.selectedIndex >= 0 && clipboardPanel.selectedIndex < clipboardPanel.filteredItems.length) {
                var item = clipboardPanel.filteredItems[clipboardPanel.selectedIndex];
                if (item) {
                    applyCliphist.targetLine = item.clipLine;
                    applyCliphistTimer.start();
                }
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Delete) {
            if (searchInput.activeFocus && !(event.modifiers & Qt.ShiftModifier) && (searchInput.cursorPosition < searchInput.text.length || searchInput.selectedText.length > 0)) {
                return;
            }
            if (clipboardPanel.selectedIndex >= 0 && clipboardPanel.selectedIndex < clipboardPanel.filteredItems.length) {
                var itemToDelete = clipboardPanel.filteredItems[clipboardPanel.selectedIndex];
                if (itemToDelete) {
                    clipboardPanel.deleteEntry(itemToDelete.clipLine, itemToDelete.clipId);
                }
            }
            event.accepted = true;
            return;
        }

        if (!searchInput.activeFocus) {
            if (event.key === Qt.Key_Backspace && searchInput.text.length > 0) {
                searchInput.forceActiveFocus();
                searchInput.text = searchInput.text.slice(0, -1);
                searchInput.cursorPosition = searchInput.text.length;
                event.accepted = true;
                return;
            }
            if (event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                var code = event.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    searchInput.forceActiveFocus();
                    searchInput.text += event.text;
                    searchInput.cursorPosition = searchInput.text.length;
                    event.accepted = true;
                    return;
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        InverseRadius {
            cornerPosition: "bottomLeft"
            sideAxis: "horizontal"
            sideLength: clipboardPanel.targetWidth
            sideMaxLength: clipboardPanel.targetWidth - containerRect.topRightRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignLeft
            expandingH: clipboardPanel.expanded
            expandingV: clipboardPanel.expanded
        }

        // ── Visual panel (slides out from the left) ───────────────────────────
        Rectangle {
            id: containerRect
            Layout.fillWidth: true
            Layout.fillHeight: true

            color: Qt.rgba(Theme.dark.base.r, Theme.dark.base.g, Theme.dark.base.b, Theme.moduleOpacity)

            topRightRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            bottomRightRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topLeftRadius: 0
            bottomLeftRadius: 0

            clip: true

            BaseCard {
                id: mainCard
                anchors.fill: parent
                anchors.margins: Theme.cardMargin
                hasHeader: true
                headerIcon: ""
                headerTitle: "Clipboard"

                headerControls: [
                    Rectangle {
                        implicitHeight: 20
                        implicitWidth: clipCountText.implicitWidth + 10
                        radius: 10
                        color: Qt.rgba(Theme.statusBlue.r, Theme.statusBlue.g, Theme.statusBlue.b, 0.2)
                        visible: clipboardPanel.allItems.length > 0
                        Layout.alignment: Qt.AlignVCenter

                        Text {
                            id: clipCountText
                            anchors.centerIn: parent
                            text: searchInput.text.trim().length > 0
                                ? (clipboardPanel.filteredItems.length + " / " + clipboardPanel.allItems.length)
                                : (clipboardPanel.allItems.length + (clipboardPanel.allItems.length === 1 ? " item" : " items"))
                            color: Theme.statusBlue
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize * 0.7
                            font.bold: true
                        }
                    },

                    HeaderButton {
                        id: clearAllBtn
                        visible: clipboardPanel.allItems.length > 0
                        property bool confirming: false
                        hasBorder: true
                        icon: confirming ? "Confirm?" : "󰆴 Clear"
                        iconSize: Math.round(Theme.fontSize * 0.78)
                        iconColor: confirming ? Theme.statusRed : Theme.textPrimary
                        normalBorderColor: confirming
                            ? Qt.rgba(Theme.statusRed.r, Theme.statusRed.g, Theme.statusRed.b, 0.65)
                            : Qt.rgba(Theme.palettePaper.r, Theme.palettePaper.g, Theme.palettePaper.b, 0.35)
                        hoverBorderColor: confirming
                            ? Theme.statusRed
                            : Qt.rgba(Theme.palettePaper.r, Theme.palettePaper.g, Theme.palettePaper.b, 0.75)
                        normalBgColor: confirming
                            ? Qt.rgba(Theme.statusRed.r, Theme.statusRed.g, Theme.statusRed.b, 0.18)
                            : "transparent"
                        hoverBgColor: confirming
                            ? Qt.rgba(Theme.statusRed.r, Theme.statusRed.g, Theme.statusRed.b, 0.28)
                            : Qt.rgba(Theme.palettePaper.r, Theme.palettePaper.g, Theme.palettePaper.b, 0.08)

                        Timer {
                            id: resetConfirmTimer
                            interval: 3000
                            repeat: false
                            onTriggered: clearAllBtn.confirming = false
                        }

                        onClicked: {
                            if (confirming) {
                                confirming = false;
                                resetConfirmTimer.stop();
                                clipboardPanel.wipeAll();
                            } else {
                                confirming = true;
                                resetConfirmTimer.restart();
                            }
                        }
                    },

                    HeaderButton {
                        icon: "󰅖"
                        iconSize: Theme.fontSize + 1
                        onClicked: clipboardPanel.closeMenu()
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

                    // Search field styled like card items with left icon bay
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

                        TapHandler {
                            onTapped: searchInput.forceActiveFocus()
                        }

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
                            selectByMouse: true

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Search clipboard..."
                                color: Theme.textPrimary
                                opacity: 0.5
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                visible: !searchInput.text.length
                            }

                            onTextChanged: clipboardPanel.applyFilter(0)

                            // Forward arrow keys / enter / escape / delete to the panel
                            Keys.forwardTo: [clipboardPanel]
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
                        id: listContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Item {
                            id: listMask
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            layer.smooth: true

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.cardItemRadius
                                color: "black"
                            }
                        }

                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.smooth: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: listMask
                            }

                            ListView {
                                id: list
                                anchors.fill: parent
                                clip: true
                                spacing: 5

                                model: clipboardPanel.filteredItems
                                delegate: ListButton {
                                    id: delegateItem
                                    required property var modelData
                                    required property int index

                                    width: list.width
                                    implicitWidth: list.width

                                    readonly property bool isSelected: clipboardPanel.selectedIndex === index
                                    readonly property string currentClipId: modelData.clipId || ""
                                    readonly property bool isImage: modelData.isImage
                                    readonly property string imagePath: currentClipId !== "" ? "/tmp/qs-cliphist/img-" + currentClipId + ".png" : ""

                                    implicitHeight: isImage ? 136 : Theme.listHeight
                                    height: implicitHeight
                                    highlighted: isSelected
                                    hoverEnabled: false
                                    rightPadding: 8

                                    Process {
                                        id: decodeImage
                                        command: ["bash", "-c", "if [ ! -f \"$2\" ]; then mkdir -p \"$(dirname \"$2\")\" && printf '%s\\n' \"$1\" | cliphist decode > \"$2\"; fi", "--", delegateItem.modelData.clipLine, delegateItem.imagePath]
                                        onExited: {
                                            if (delegateItem.isImage) {
                                                img.source = "file://" + delegateItem.imagePath;
                                            }
                                        }
                                    }

                                    onCurrentClipIdChanged: {
                                        img.source = "";
                                        if (delegateItem.isImage) {
                                            decodeImage.running = false;
                                            decodeImage.running = true;
                                        }
                                    }

                                    Component.onCompleted: {
                                        if (delegateItem.isImage) {
                                            decodeImage.running = true;
                                        }
                                    }

                                    onEntered: clipboardPanel.selectedIndex = index
                                    onClicked: {
                                        applyCliphist.targetLine = delegateItem.modelData.clipLine;
                                        applyCliphistTimer.start();
                                    }

                                    iconContent: ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Text {
                                            text: delegateItem.isImage ? "󰋩" : "󰅌"
                                            color: delegateItem.iconColor
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize + 2
                                            font.bold: true
                                            Layout.alignment: Qt.AlignHCenter
                                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        }

                                        Text {
                                            text: "#" + (delegateItem.index + 1)
                                            color: delegateItem.iconColor
                                            opacity: delegateItem.lit ? 0.75 : 0.55
                                            font.family: Theme.font
                                            font.pixelSize: Math.round(Theme.fontSize * 0.68)
                                            font.bold: true
                                            Layout.alignment: Qt.AlignHCenter
                                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    content: [
                                        // Text entry content
                                        ColumnLayout {
                                            visible: !delegateItem.isImage
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 2

                                            Text {
                                                Layout.fillWidth: true
                                                text: delegateItem.modelData.clipContent
                                                color: delegateItem.primaryTextColor
                                                font.family: Theme.font
                                                font.pixelSize: Theme.fontSize
                                                font.bold: true
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: delegateItem.modelData.clipContent.length + (delegateItem.modelData.clipContent.length === 1 ? " character" : " characters")
                                                color: delegateItem.primaryTextColor
                                                opacity: delegateItem.lit ? 0.72 : 0.55
                                                font.family: Theme.font
                                                font.pixelSize: Math.round(Theme.fontSize * 0.75)
                                                elide: Text.ElideRight
                                            }
                                        },

                                        // Image entry content
                                        Item {
                                            id: imgWrapper
                                            visible: delegateItem.isImage
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.topMargin: 6
                                            Layout.bottomMargin: 6

                                            Image {
                                                id: img
                                                anchors.fill: parent
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                smooth: true
                                                visible: false
                                            }

                                            Item {
                                                id: imgMask
                                                anchors.fill: parent
                                                visible: false
                                                layer.enabled: true
                                                layer.smooth: true

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: Theme.innerElementRadius
                                                    color: "black"
                                                }
                                            }

                                            MultiEffect {
                                                anchors.fill: parent
                                                source: img
                                                maskEnabled: true
                                                maskSource: imgMask
                                                visible: img.status === Image.Ready
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: Theme.innerElementRadius
                                                color: "transparent"
                                                border.width: 1
                                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                            }
                                        }
                                    ]

                                    trailing: ListButton {
                                        id: deleteItemBtn
                                        iconOnly: true
                                        icon: "󰅖"
                                        iconSize: 12
                                        variant: "red"
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: Theme.innerElementRadius + 3
                                        opacity: (delegateItem.lit || deleteItemBtn.hovered) ? 1.0 : 0.45
                                        Behavior on opacity { NumberAnimation { duration: 150 } }
                                        onClicked: clipboardPanel.deleteEntry(delegateItem.modelData.clipLine, delegateItem.currentClipId)
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: clipboardPanel.filteredItems.length === 0 && !fetchCliphist.running
                            spacing: 8

                            Text {
                                text: searchInput.text.trim().length > 0 ? "󰍉" : ""
                                font.family: Theme.font
                                font.pixelSize: 32
                                color: Theme.textPrimary
                                opacity: 0.35
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: searchInput.text.trim().length > 0 ? "No matching items" : "Clipboard history is empty"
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

        InverseRadius {
            cornerPosition: "topLeft"
            sideAxis: "horizontal"
            sideLength: clipboardPanel.targetWidth
            sideMaxLength: clipboardPanel.targetWidth - containerRect.topRightRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignLeft
            expandingH: clipboardPanel.expanded
            expandingV: clipboardPanel.expanded
        }
    }
}
