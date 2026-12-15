import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import "../elements"
import "../services"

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

    readonly property var _searchInput: contentLoader.item ? contentLoader.item.searchInputItem : null
    readonly property var _clearAllBtn: contentLoader.item ? contentLoader.item.clearAllBtnItem : null
    readonly property var _list: contentLoader.item ? contentLoader.item.listItem : null

    color: "transparent"
    clip: true

    onExpandedChanged: {
        if (expanded) {
            Qt.callLater(function() {
                if (clipboardPanel.expanded && clipboardPanel._searchInput) {
                    clipboardPanel._searchInput.forceActiveFocus();
                }
            });
        } else {
            clipboardPanel.selectedIndex = -1;
            if (clipboardPanel._searchInput) {
                clipboardPanel._searchInput.text = "";
            }
            if (clipboardPanel._clearAllBtn) {
                clipboardPanel._clearAllBtn.confirming = false;
            }
        }
    }

    implicitWidth: expanded ? targetWidth : 0
    Behavior on implicitWidth { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint } }
    implicitHeight: Math.round((targetHeight + targetHeight / 8) / 2) * 2

    Process {
        id: fetchCliphist
        command: ["bash", "-c", "cliphist list"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() !== "") {
                    // Format: "ID\tDATA" or "ID  DATA".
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
            clipboardPanel.expanded = true;
            clipboardPanel.applyFilter(0);
            if (clipboardPanel._searchInput) {
                clipboardPanel._searchInput.forceActiveFocus();
            }
            Qt.callLater(function() {
                if (clipboardPanel.expanded && clipboardPanel._searchInput) {
                    clipboardPanel._searchInput.forceActiveFocus();
                }
            });
        }
    }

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

    function applyFilter(preferredIndex) {
        var query = clipboardPanel._searchInput ? clipboardPanel._searchInput.text : "";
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
        if (clipboardPanel._list) {
            clipboardPanel._list.currentIndex = clipboardPanel.selectedIndex;
            if (clipboardPanel.selectedIndex === 0 && clipboardPanel.filteredItems.length > 0) {
                clipboardPanel._list.positionViewAtBeginning();
            }
        }
    }

    function openMenu() {
        fetchCliphist.running = false;
        clipboardPanel._pendingItems = [];
        clipboardPanel.allItems = [];
        clipboardPanel.filteredItems = [];
        clipboardPanel.selectedIndex = -1;
        if (clipboardPanel._searchInput) {
            clipboardPanel._searchInput.text = "";
        }
        fetchCliphist.running = true;
    }

    function closeMenu() {
        fetchCliphist.running = false;
        clipboardPanel.expanded = false;
        clipboardPanel.selectedIndex = -1;
        if (clipboardPanel._searchInput) {
            clipboardPanel._searchInput.text = "";
        }
        if (clipboardPanel._clearAllBtn) {
            clipboardPanel._clearAllBtn.confirming = false;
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

        if (clipboardPanel.expanded && clipboardPanel._searchInput) {
            clipboardPanel._searchInput.forceActiveFocus();
        }
    }

    function wipeAll() {
        clipboardPanel._pendingItems = [];
        clipboardPanel.allItems = [];
        clipboardPanel.filteredItems = [];
        clipboardPanel.selectedIndex = -1;
        if (clipboardPanel._list) {
            clipboardPanel._list.currentIndex = -1;
        }
        if (clipboardPanel._searchInput) {
            clipboardPanel._searchInput.text = "";
        }
        Quickshell.execDetached([
            "bash", "-c",
            "cliphist wipe && rm -rf /tmp/qs-cliphist/*"
        ]);
    }

    // Keybind trigger: Super+V.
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
            if (clipboardPanel._searchInput) {
                clipboardPanel._searchInput.forceActiveFocus();
                clipboardPanel._searchInput.selectAll();
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Down) {
            if (clipboardPanel.filteredItems.length > 0) {
                if (clipboardPanel.selectedIndex < clipboardPanel.filteredItems.length - 1) clipboardPanel.selectedIndex++;
                else clipboardPanel.selectedIndex = 0;
                if (clipboardPanel._list) {
                    clipboardPanel._list.currentIndex = clipboardPanel.selectedIndex;
                    clipboardPanel._list.positionViewAtIndex(clipboardPanel.selectedIndex, ListView.Visible);
                }
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Up) {
            if (clipboardPanel.filteredItems.length > 0) {
                if (clipboardPanel.selectedIndex > 0) clipboardPanel.selectedIndex--;
                else clipboardPanel.selectedIndex = clipboardPanel.filteredItems.length - 1;
                if (clipboardPanel._list) {
                    clipboardPanel._list.currentIndex = clipboardPanel.selectedIndex;
                    clipboardPanel._list.positionViewAtIndex(clipboardPanel.selectedIndex, ListView.Visible);
                }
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
            var si = clipboardPanel._searchInput;
            if (si && si.activeFocus && !(event.modifiers & Qt.ShiftModifier) && (si.cursorPosition < si.text.length || si.selectedText.length > 0)) {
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

        var search = clipboardPanel._searchInput;
        if (search && !search.activeFocus) {
            if (event.key === Qt.Key_Backspace && search.text.length > 0) {
                search.forceActiveFocus();
                search.text = search.text.slice(0, -1);
                search.cursorPosition = search.text.length;
                event.accepted = true;
                return;
            }
            if (event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                var code = event.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    search.forceActiveFocus();
                    search.text += event.text;
                    search.cursorPosition = search.text.length;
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
            visible: clipboardPanel.expanded || clipboardPanel.implicitWidth > 0.5

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: clipboardPanel.expanded || clipboardPanel.implicitWidth > 0.5
                sourceComponent: clipboardCardComponent
                onActiveChanged: {
                    if (!active) {
                        clipboardPanel.allItems = [];
                        clipboardPanel.filteredItems = [];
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

    Component {
        id: clipboardCardComponent

        BaseCard {
            id: mainCard
            shadowEnabled: false
            anchors.fill: parent
            anchors.margins: Theme.cardMargin
            hasHeader: true
            headerIcon: ""
            headerTitle: "Clipboard"

            property alias searchInputItem: searchInput
            property alias clearAllBtnItem: clearAllBtn
            property alias listItem: list

            Component.onCompleted: {
                clipboardPanel.applyFilter(0);
                if (clipboardPanel.expanded) {
                    searchInput.forceActiveFocus();
                }
            }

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
                        font.pixelSize: Math.round(Theme.fontSize * 0.7)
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
                        id: listClipWrapper
                        anchors.fill: parent
                        layer.enabled: listClipWrapper.visible && listClipWrapper.width > 1 && listClipWrapper.height > 1
                        layer.smooth: true
                        layer.effect: ShaderEffect {
                            fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                            property vector2d itemSize: Qt.vector2d(listClipWrapper.width, listClipWrapper.height)
                            property vector2d uvScale: Qt.vector2d(1.0, 1.0)
                            property real radius: Theme.cardItemRadius
                            property real brightness: 0.0
                            property real contrast: 0.0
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
                                            mipmap: true
                                            visible: false
                                        }

                                        ShaderEffect {
                                            anchors.fill: parent
                                            fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                                            visible: img.status === Image.Ready
                                            property var source: img
                                            readonly property real _srcAspect: (img.implicitWidth > 0 && img.implicitHeight > 0) ? (img.implicitWidth / img.implicitHeight) : 1.0
                                            readonly property real _dstAspect: (width > 0 && height > 0) ? (width / height) : 1.0
                                            property vector2d itemSize: Qt.vector2d(width, height)
                                            property vector2d uvScale: _srcAspect > _dstAspect
                                                ? Qt.vector2d(_dstAspect / _srcAspect, 1.0)
                                                : Qt.vector2d(1.0, _srcAspect / _dstAspect)
                                            property real radius: Theme.innerElementRadius
                                            property real brightness: 0.0
                                            property real contrast: 0.0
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
}
