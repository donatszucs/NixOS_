import QtQuick
import QtQuick.Layouts
import Quickshell.Io

import "../elements"
import "../services"

Rectangle {
    id: savedPanel

    property real targetHeight: 48
    property bool expanded: false
    property string screenName: ""
    property var slots: []
    property int selectedIndex: -1
    property bool _slotsLoaded: false
    property string _pendingAddText: ""

    focus: expanded
    color: "transparent"

    implicitHeight: expanded ? targetHeight : 0
    implicitWidth: mainLayout.implicitWidth

    Behavior on implicitHeight {
        NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutQuint }
    }
    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint }
    }

    IpcHandler {
        target: "savedmenu-" + savedPanel.screenName
        function toggle(): void {
            if (savedPanel.expanded) {
                savedPanel.closeMenu();
            } else if (!SharedState.vramSavingMode) {
                savedPanel.openMenu();
            }
        }
        function add(): void {
            savedPanel.triggerAddClipboard();
        }
    }

    Keys.onPressed: event => {
        if (!expanded) return;

        if (event.key === Qt.Key_Escape) {
            savedPanel.closeMenu();
            event.accepted = true;
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            var slotNum = event.key - Qt.Key_1;
            if (slotNum < savedPanel.slots.length) {
                var itm = savedPanel.slots[slotNum];
                savedPanel.pasteSlot(typeof itm === "string" ? itm : itm.text);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
            savedPanel.triggerAddClipboard();
            event.accepted = true;
        } else if (event.key === Qt.Key_Left) {
            if (savedPanel.slots.length > 0) {
                if (savedPanel.selectedIndex <= 0) savedPanel.selectedIndex = savedPanel.slots.length - 1;
                else savedPanel.selectedIndex--;
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            if (savedPanel.slots.length > 0) {
                if (savedPanel.selectedIndex >= savedPanel.slots.length - 1) savedPanel.selectedIndex = 0;
                else savedPanel.selectedIndex++;
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (savedPanel.selectedIndex >= 0 && savedPanel.selectedIndex < savedPanel.slots.length) {
                var selItem = savedPanel.slots[savedPanel.selectedIndex];
                savedPanel.pasteSlot(typeof selItem === "string" ? selItem : selItem.text);
            }
            event.accepted = true;
        }
    }

    function openMenu() {
        savedPanel.loadSlots();
        savedPanel.expanded = true;
        savedPanel.selectedIndex = -1;
        savedPanel.forceActiveFocus();
    }

    function closeMenu() {
        savedPanel.expanded = false;
        savedPanel.selectedIndex = -1;
    }

    function pasteSlot(textToPaste) {
        if (!textToPaste) return;
        savedPanel.closeMenu();
        applyPasteProc.targetText = textToPaste;
        applyPasteTimer.start();
    }

    function removeSlot(index) {
        if (index >= 0 && index < savedPanel.slots.length) {
            var list = savedPanel.slots.slice();
            list.splice(index, 1);
            savedPanel.slots = list;
            savedPanel.saveSlots();
        }
    }

    function triggerAddClipboard() {
        savedPanel.clipboardAccumulator = "";
        readClipboardProc.running = true;
    }

    function addSlot(newText) {
        if (!newText || newText.trim() === "") {
            return;
        }

        var list = savedPanel.slots.slice();
        var filtered = list.filter(function(item) {
            var existing = typeof item === "string" ? item : item.text;
            return existing !== newText;
        });

        filtered.push({
            "text": newText,
            "label": newText
        });

        savedPanel.slots = filtered;
        savedPanel.saveSlots();
    }

    property string loadAccumulator: ""

    Process {
        id: loadProc
        command: [
            "bash",
            "-c",
            "if [ -f \"$HOME/.local/state/quickshell/saved_slots.json\" ]; then cat \"$HOME/.local/state/quickshell/saved_slots.json\"; else echo '[]'; fi"
        ]
        stdout: SplitParser {
            onRead: line => {
                savedPanel.loadAccumulator += line + "\n";
            }
        }
        onExited: (code, status) => {
            if (code === 0 && savedPanel.loadAccumulator.trim().length > 0) {
                try {
                    var parsed = JSON.parse(savedPanel.loadAccumulator);
                    if (Array.isArray(parsed)) {
                        savedPanel.slots = parsed.map(function(item) {
                            if (typeof item === "string") {
                                return { text: item, label: item };
                            }
                            return item;
                        });
                    }
                } catch(e) {
                    console.log("Error reading saved_slots.json:", e);
                }
            }
            savedPanel.loadAccumulator = "";
            savedPanel._slotsLoaded = true;
            if (savedPanel._pendingAddText !== "") {
                var pending = savedPanel._pendingAddText;
                savedPanel._pendingAddText = "";
                savedPanel.addSlot(pending);
            }
        }
    }

    function loadSlots() {
        savedPanel.loadAccumulator = "";
        loadProc.running = false;
        loadProc.running = true;
    }

    Process {
        id: saveProc
        property string jsonData: "[]"
        command: [
            "bash",
            "-c",
            "mkdir -p \"$HOME/.local/state/quickshell\" && printf '%s' \"$0\" > \"$HOME/.local/state/quickshell/saved_slots.json\"",
            jsonData
        ]
    }

    function saveSlots() {
        saveProc.jsonData = JSON.stringify(savedPanel.slots, null, 2);
        saveProc.running = true;
    }

    property string clipboardAccumulator: ""

    Process {
        id: readClipboardProc
        command: ["wl-paste", "--no-newline"]
        stdout: SplitParser {
            onRead: line => {
                if (savedPanel.clipboardAccumulator.length > 0) savedPanel.clipboardAccumulator += "\n";
                savedPanel.clipboardAccumulator += line;
            }
        }
        onExited: (code, status) => {
            if (code === 0 && savedPanel.clipboardAccumulator.length > 0) {
                if (!savedPanel._slotsLoaded) {
                    savedPanel._pendingAddText = savedPanel.clipboardAccumulator;
                    savedPanel.loadSlots();
                } else {
                    savedPanel.addSlot(savedPanel.clipboardAccumulator);
                }
            }
            savedPanel.clipboardAccumulator = "";
        }
    }

    // Wait for panel close so wtype targets the previous window.
    Timer {
        id: applyPasteTimer
        interval: 60
        repeat: false
        onTriggered: {
            applyPasteProc.running = true;
        }
    }

    Process {
        id: applyPasteProc
        property string targetText: ""
        command: [
            "bash",
            "-c",
            "printf '%s' \"$0\" | wl-copy && sleep 0.08 && wtype -M ctrl -k v -m ctrl",
            targetText
        ]
    }

    RowLayout {
        id: mainLayout
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        height: savedPanel.implicitHeight
        spacing: 0

        InverseRadius {
            id: leftWing
            cornerPosition: "bottomRight"
            sideAxis: "vertical"
            sideLength: savedPanel.targetHeight
            sideMaxLength: Math.max(1, savedPanel.targetHeight - containerRect.topLeftRadius)
            color: containerRect.color
            Layout.alignment: Qt.AlignBottom
            expandingV: savedPanel.expanded
            expandingH: savedPanel.expanded
        }

        Rectangle {
            id: containerRect
            implicitHeight: savedPanel.implicitHeight
            implicitWidth: contentLoader.item ? (contentLoader.item.implicitWidth + 24) : 120
            color: Qt.rgba(Theme.dark.base.r, Theme.dark.base.g, Theme.dark.base.b, Theme.moduleOpacity)
            topLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topRightRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            bottomLeftRadius: 0
            bottomRightRadius: 0
            border.width: 0
            clip: true
            visible: savedPanel.expanded || savedPanel.implicitHeight > 0.5

            Behavior on implicitWidth {
                NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
            }

            Loader {
                id: contentLoader
                anchors.centerIn: parent
                active: savedPanel.expanded || savedPanel.implicitHeight > 0.5
                sourceComponent: savedRowComponent
            }
        }

        InverseRadius {
            id: rightWing
            cornerPosition: "bottomLeft"
            sideAxis: "vertical"
            sideLength: savedPanel.targetHeight
            sideMaxLength: Math.max(1, savedPanel.targetHeight - containerRect.topLeftRadius)
            color: containerRect.color
            Layout.alignment: Qt.AlignBottom
            expandingV: savedPanel.expanded
            expandingH: savedPanel.expanded
        }
    }

    Component {
        id: savedRowComponent

        RowLayout {
            id: contentRow
            spacing: 6

            Text {
                visible: savedPanel.slots.length === 0
                text: "No saved items (click + to add clipboard)"
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                opacity: 0.55
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: 6
                Layout.rightMargin: 4
            }

            Row {
                id: slotsRow
                spacing: 6
                Layout.alignment: Qt.AlignVCenter
                visible: savedPanel.slots.length > 0

                Repeater {
                    model: savedPanel.slots

                    delegate: ModuleButton {
                        id: slotBtn
                        required property int index
                        required property var modelData

                        readonly property string itemText: typeof modelData === "string" ? modelData : modelData.text
                        readonly property bool isEmoji: itemText.length <= 2
                        readonly property bool isSelected: savedPanel.selectedIndex === index

                        variant: isSelected ? "light" : "neutral"
                        radius: height / 2
                        border.width: 0

                        implicitHeight: 32
                        implicitWidth: isEmoji ? 38 : Math.min(180, Math.max(52, marqueeItem.implicitWidth + 24))
                        label: isEmoji ? itemText : ""
                        textFont: 18
                        cursorShape: Qt.PointingHandCursor
                        Layout.alignment: Qt.AlignVCenter

                        HoverMarqueeText {
                            id: marqueeItem
                            visible: !slotBtn.isEmoji
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, slotBtn.width - 20)

                            text: slotBtn.itemText
                            textMaxWidth: 156
                            textColor: slotBtn.textColor
                            fontFamily: Theme.font
                            pixelSize: Theme.fontSize - 1
                            fontBold: true
                            forceHovered: slotBtn.hovered
                            horizontalAlignment: Text.AlignHCenter
                        }

                        onClicked: {
                            savedPanel.pasteSlot(itemText)
                        }

                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: {
                                savedPanel.removeSlot(index)
                            }
                        }
                    }
                }
            }

            ModuleButton {
                id: addBtn
                variant: "light"
                radius: height / 2
                border.width: 0
                implicitHeight: 32
                implicitWidth: 36
                label: "󰐕"
                textFont: Theme.fontSize + 2
                cursorShape: Qt.PointingHandCursor
                Layout.alignment: Qt.AlignVCenter

                onClicked: {
                    savedPanel.triggerAddClipboard()
                }
            }
        }
    }
}
