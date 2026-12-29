import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Hyprland

import "../elements"
import "../services"
import "LauncherProviders.js" as Providers

ModuleButton {
    id: launcherModule
    label: ""
    noHoverColorChange: launcherModule.expanded
    noPressColorChange: launcherModule.expanded
    property string screenName: ""
    property int activeDragCount: (activeWorkspaces ? activeWorkspaces.activeDragCount : 0) + (otherWorkspaces ? otherWorkspaces.activeDragCount : 0) + (specialWorkspaces ? specialWorkspaces.activeDragCount : 0)
    clip: false
    color: "transparent"
    border.width: 0

    property bool shadowEnabled: true
    property color shadowColor: Qt.rgba(0, 0, 0, 0.85)
 
    function collapseModule() {
        launcherModule.expanded = false
    }

    onClicked: {
        if (!launcherModule.expanded) {
            launcherModule.openLauncher()
        }
    }

    onExpandedChanged: {
        if (expanded) {
            SharedState.setActiveModule(launcherModule)
        } else {
            launcherModule.cancelAsyncSearches()
            SharedState.clearActiveModule(launcherModule)
        }
    }

    signal toggleWallpaperPicker()
    signal toggleBitwardenMenu()
    signal toggleClipboardHistory()
    signal requestContextMenu(var windowData, var globalPos)
    signal requestPreview(var windowData, var globalPos)
    signal dismissPreview(string address)

    property alias activeWorkspaces: activeWorkspaces

    property int  panelWidth:  400
    property int  maxVisible:  6
    property int  padding:    Theme.cardPadding

    property var filteredItems: []
    property string activeMode: "app"
    property string activeModeLabel: ""
    property string activeModeIcon: ""
    property var pathBinaries: []
    property bool pathLoaded: false
    property int fileSearchSeq: 0
    property string pendingFileQuery: ""

    function isSpecialActive(specName) {
        return SystemServices.isSpecialActive(specName);
    }

    radius: launcherModule.expanded ? Theme.cardRadius : (Theme.moduleEdgeRadius - 2)
    Behavior on radius { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }
    
    anchors.topMargin: 4
    cursorShape: launcherModule.expanded ? Qt.ArrowCursor : Qt.PointingHandCursor

    hovered: !launcherModule.expanded && menuMouseArea.containsMouse
    pressed: !launcherModule.expanded && menuMouseArea.pressed

    property real expandWidthProgress: launcherModule.expanded ? 1.0 : 0.0
    Behavior on expandWidthProgress { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic } }

    readonly property real _headerExpandedInset: (Theme.cardHeaderHeight - (Theme.moduleHeight - 4)) / 2
    property real headerHorizontalMargin: launcherModule.expanded ? _headerExpandedInset : 0
    Behavior on headerHorizontalMargin { NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic } }

    readonly property real _collapsedWidth: headerRow.implicitWidth
    readonly property real _expandedWidth: Math.max(panelWidth, _collapsedWidth + _headerExpandedInset * 2)
    readonly property real _expandedHeight: Theme.cardHeaderHeight + bodyCol.implicitHeight + Theme.cardPadding * 2

    implicitWidth:  _collapsedWidth + (_expandedWidth - _collapsedWidth) * expandWidthProgress
    implicitHeight: launcherModule.expanded ? _expandedHeight : (Theme.moduleHeight - 4)

    Behavior on implicitHeight { NumberAnimation { duration: Theme.verticalDuration;   easing.type: Easing.OutCubic } }
    onImplicitHeightChanged: {
        if (!expanded && implicitHeight <= Theme.moduleHeight) {
            filteredItems = []
            activeMode = "app"
            activeModeLabel = ""
            activeModeIcon = ""
        }
    }

    property real normalScale: 1.0
    property real hoverScale: 0.96
    property real pressedScale: 0.90

    states: [
        State {
            name: "expanded"
            when: launcherModule.expanded
            PropertyChanges {
                target: launcherModule
                anchors.topMargin: 300
            }
        },
        State {
            name: "collapsed"
            when: !launcherModule.expanded
            PropertyChanges {
                target: launcherModule
                anchors.topMargin: 4
            }
        }
    ]

    transitions: [
        Transition {
            to: "expanded"
            NumberAnimation {
                properties: "anchors.topMargin"
                duration: Theme.verticalDuration * 1.5
                easing.type: Easing.OutBack
                easing.overshoot: 1.3
            }
        },
        Transition {
            to: "collapsed"
            NumberAnimation {
                properties: "anchors.topMargin"
                duration: Theme.verticalDuration * 1.5
                easing.type: Easing.OutBack
                easing.overshoot: 1.3
            }
        }
    ]

    Rectangle {
        id: background
        anchors.fill: parent
        z: -1

        radius: launcherModule.radius

        color: launcherModule.colorAdaptive
        border.color: launcherModule.borderColorAdaptive
        border.width: 0

        Behavior on color {
            ColorAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
        }
    }

    OuterShadow {
        z: -2
        radius: launcherModule.radius
        shadowEnabled: launcherModule.shadowEnabled
        shadowColor: launcherModule.shadowColor
        ambientEnabled: true
        contactShadowOpacity: 0
        shadowBlur: launcherModule.expanded ? 1.4 : 1.0
        shadowVerticalOffset: 4
        shadowHorizontalOffset: 0
    }

    function cancelAsyncSearches() {
        fileSearchTimer.stop()
        fileSearchProc.running = false
        fileSearchSeq++
    }

    function dispatchExec(cmd) {
        Hyprland.dispatch("hl.dsp.exec_cmd(" + Providers.luaLongString(cmd) + ")")
    }

    function makeInfoItem(title, subtitle, glyph) {
        return {
            kind: "info",
            title: title,
            subtitle: subtitle || "",
            iconSource: "",
            glyph: glyph || "󰋼",
            glyphSize: 18,
            trailingIcon: "",
            actionData: {}
        }
    }

    function collectWindowItems(query) {
        var workspaces = (Hyprland.workspaces && Hyprland.workspaces.values) ? Hyprland.workspaces.values : []
        var scored = []

        for (var i = 0; i < workspaces.length; i++) {
            var ws = workspaces[i]
            if (!ws || !ws.toplevels || !ws.toplevels.values) continue
            var wsName = ws.name ? String(ws.name) : String(ws.id)
            var isSpecial = wsName.indexOf("special:") === 0
            var specialName = isSpecial ? wsName.substring(8) : ""
            var wsLabel = isSpecial ? specialName : ("ws " + ws.id)
            var monName = (ws.monitor && ws.monitor.name) ? String(ws.monitor.name) : ""
            var toplevels = ws.toplevels.values

            for (var j = 0; j < toplevels.length; j++) {
                var t = toplevels[j]
                if (!t || t.address === undefined) continue
                var appId = ""
                if (t.wayland && t.wayland.appId) appId = String(t.wayland.appId)
                else if (t.x11 && t.x11.appId) appId = String(t.x11.appId)
                else if (t.lastIpcObject && t.lastIpcObject.class) appId = String(t.lastIpcObject.class)

                var title = (t.title && String(t.title).trim() !== "") ? String(t.title) : (appId || "Window")
                var searchStr = title + " " + appId + " " + wsLabel
                var score = query ? Providers.fuzzyScore(searchStr, query) : 1
                if (score <= 0) continue

                var sub = appId
                var loc = monName ? (wsLabel + " (" + monName + ")") : wsLabel
                sub = sub ? (sub + "  •  " + loc) : loc

                scored.push({
                    score: score,
                    item: {
                        kind: "window",
                        title: title,
                        subtitle: sub,
                        iconSource: SystemServices.resolveWindowIcon(appId, title),
                        glyph: "󰖯",
                        glyphSize: 18,
                        trailingIcon: "󰅂",
                        actionData: {
                            address: String(t.address),
                            isSpecial: isSpecial,
                            specialName: specialName
                        }
                    }
                })
            }
        }

        if (scored.length === 0) {
            return [makeInfoItem("No open windows", query ? ("No match for " + query) : "", "󰖯")]
        }

        scored.sort(function(a, b) {
            return b.score - a.score || a.item.title.localeCompare(b.item.title)
        })

        var out = []
        for (var k = 0; k < scored.length; k++) {
            out.push(scored[k].item)
        }
        return out
    }

    function updateResults(rawText) {
        var parsed = Providers.parseQuery(rawText)
        var prevMode = launcherModule.activeMode
        launcherModule.activeMode = parsed.mode
        launcherModule.activeModeLabel = parsed.modeLabel
        launcherModule.activeModeIcon = parsed.modeIcon

        if (prevMode !== parsed.mode || parsed.mode !== "file") {
            launcherModule.cancelAsyncSearches()
        }

        if (parsed.mode === "app") {
            var all = SystemServices.sortedDesktopEntries
            var q = parsed.arg
            var scoredApps = []
            for (var i = 0; i < all.length; i++) {
                var entry = all[i]
                var score = Providers.scoreDesktopEntry(entry, q)
                if (score <= 0) continue
                var sub = (entry.genericName && entry.genericName !== entry.name)
                    ? entry.genericName
                    : (entry.comment || "")
                scoredApps.push({
                    score: score,
                    name: entry.name || "",
                    item: {
                        kind: "app",
                        title: entry.name || entry.id || "",
                        subtitle: sub,
                        iconSource: entry.icon !== "" ? Quickshell.iconPath(entry.icon) : "",
                        glyph: "󰣆",
                        glyphSize: 18,
                        trailingIcon: "󰅂",
                        actionData: entry
                    }
                })
            }
            if (q) {
                scoredApps.sort(function(a, b) {
                    return b.score - a.score || a.name.localeCompare(b.name)
                })
            }
            var appItems = []
            for (var a = 0; a < scoredApps.length; a++) {
                appItems.push(scoredApps[a].item)
            }
            filteredItems = appItems
        } else if (parsed.mode === "cmd") {
            if (!launcherModule.pathLoaded && !pathScanProc.running) {
                pathScanProc.running = true
            }
            filteredItems = Providers.filterCommands(parsed.arg, launcherModule.pathBinaries)
        } else if (parsed.mode === "file") {
            var fq = parsed.arg
            if (fq === "/" || fq === "~") {
                fileSearchTimer.stop()
                fileSearchProc.running = false
                fileSearchSeq++
                filteredItems = [makeInfoItem("Search files in ~", "Type a filename or path  •  Shift+Enter: copy path", "󰉋")]
            } else {
                pendingFileQuery = fq
                if (filteredItems.length === 0 || filteredItems[0].kind !== "file") {
                    filteredItems = [makeInfoItem("Searching...", fq, "󰉋")]
                }
                fileSearchTimer.restart()
            }
        } else if (parsed.mode === "window") {
            filteredItems = collectWindowItems(parsed.arg)
        } else if (parsed.mode === "web") {
            filteredItems = Providers.buildWebItems(parsed.arg, parsed.bang)
        }

        appList.currentIndex = 0
        if (filteredItems.length > 0) {
            appList.positionViewAtBeginning()
        }
    }

    function launchApp(entry) {
        if (!entry) return
        var cmd = ""
        if (entry.command && entry.command.length > 0) {
            cmd = entry.command.map(function(arg) {
                if (/[ \t\n\r"'$`\\]/.test(arg)) {
                    return '"' + arg.replace(/(["\\$`])/g, "\\$1") + '"'
                }
                return arg
            }).join(" ")
        } else if (entry.execString) {
            cmd = entry.execString.replace(/%[a-zA-Z]/g, "").trim()
        }

        if (entry.runInTerminal && cmd !== "") {
            cmd = "kitty -e " + cmd
        }

        if (cmd !== "") {
            launcherModule.dispatchExec(cmd)
        } else {
            entry.execute()
        }
    }

    function activateItem(item, secondary) {
        if (!item || item.kind === "info") return
        var data = item.actionData || {}

        if (item.kind === "app") {
            launcherModule.launchApp(data)
            launcherModule.expanded = false
        } else if (item.kind === "cmd") {
            var cmd = data.cmd || ""
            if (!cmd) return
            if (secondary) {
                launcherModule.dispatchExec("kitty --hold -e bash -lc " + Providers.shellQuote(cmd))
            } else {
                launcherModule.dispatchExec(cmd)
            }
            launcherModule.expanded = false
        } else if (item.kind === "file") {
            var path = data.path || ""
            if (!path) return
            if (secondary) {
                Quickshell.execDetached(["wl-copy", "--", path])
            } else if (data.isDir) {
                var qPath = Providers.shellQuote(path)
                launcherModule.dispatchExec("if command -v doublecmd >/dev/null 2>&1; then doublecmd " + qPath + "; else xdg-open " + qPath + "; fi")
            } else {
                launcherModule.dispatchExec("xdg-open " + Providers.shellQuote(path))
            }
            launcherModule.expanded = false
        } else if (item.kind === "window") {
            var cleanAddr = String(data.address || "").replace(/^0x/i, "")
            if (!cleanAddr) return
            if (secondary) {
                Hyprland.dispatch("hl.dsp.window.close({ window = 'address:0x" + cleanAddr + "' })")
                var remaining = []
                for (var i = 0; i < filteredItems.length; i++) {
                    if (filteredItems[i] !== item) remaining.push(filteredItems[i])
                }
                filteredItems = remaining.length > 0 ? remaining : [makeInfoItem("No open windows", "", "󰖯")]
                windowRefreshTimer.restart()
            } else {
                if (data.isSpecial && data.specialName && !SystemServices.isSpecialActive(data.specialName)) {
                    SystemServices.toggleSpecial(data.specialName, launcherModule.screenName)
                }
                Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + cleanAddr + "' })")
                launcherModule.expanded = false
            }
        } else if (item.kind === "web") {
            if (data.isHint && data.bang) {
                searchField.text = data.bang + " "
                launcherModule.updateResults(searchField.text)
                searchField.forceActiveFocus()
            } else if (data.url) {
                launcherModule.dispatchExec("xdg-open " + Providers.shellQuote(data.url))
                launcherModule.expanded = false
            }
        }
    }

    function handleReturn(event) {
        var idx = appList.currentIndex >= 0 ? appList.currentIndex : 0
        if (launcherModule.filteredItems.length > idx) {
            var secondary = event ? Boolean(event.modifiers & Qt.ShiftModifier) : false
            launcherModule.activateItem(launcherModule.filteredItems[idx], secondary)
        }
    }

    function handleTab() {
        var idx = appList.currentIndex >= 0 ? appList.currentIndex : 0
        if (launcherModule.filteredItems.length <= idx) return
        var item = launcherModule.filteredItems[idx]
        var data = item.actionData || {}
        if (item.kind === "cmd" && data.cmd) {
            var prefix = searchField.text.replace(/^\s+/, "").charAt(0) === "!" ? "!" : ">"
            searchField.text = prefix + " " + data.cmd
            launcherModule.updateResults(searchField.text)
        } else if (item.kind === "web" && data.isHint && data.bang) {
            searchField.text = data.bang + " "
            launcherModule.updateResults(searchField.text)
        } else if (item.kind === "file" && data.isDir && data.path) {
            searchField.text = data.path.replace(/\/+$/, "") + "/"
            launcherModule.updateResults(searchField.text)
        }
    }

    Process {
        id: pathScanProc
        command: ["bash", "-c", "IFS=:; for d in $PATH; do [ -d \"$d\" ] && find \"$d\" -maxdepth 1 \\( -type f -o -type l \\) -executable -printf '%f\\n' 2>/dev/null; done | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n")
                var bins = []
                for (var i = 0; i < lines.length; i++) {
                    var b = lines[i].trim()
                    if (b !== "") bins.push(b)
                }
                launcherModule.pathBinaries = bins
                launcherModule.pathLoaded = true
                if (launcherModule.expanded && launcherModule.activeMode === "cmd") {
                    launcherModule.updateResults(searchField.text)
                }
            }
        }
    }

    Timer {
        id: fileSearchTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!launcherModule.expanded || launcherModule.activeMode !== "file") return
            var q = launcherModule.pendingFileQuery
            if (!q || q === "/" || q === "~") return
            fileSearchProc.running = false
            launcherModule.fileSearchSeq++
            fileSearchProc.activeSeq = launcherModule.fileSearchSeq
            var script = [
                'q="$1"',
                'if [ "$q" = "~" ]; then q="$HOME/"; fi',
                'unset search_dir',
                'case "$q" in',
                '  "~/"*) q="$HOME/${q#\\~/}" ;;',
                '  "~"*) pat="${q#\\~}"; search_dir="$HOME" ;;',
                'esac',
                'if [ -z "${search_dir+x}" ]; then',
                '  if [[ "$q" == /* ]]; then',
                '    parent="${q%/*}"',
                '    base="${q##*/}"',
                '    if [ -n "$parent" ] && [ -d "$parent" ]; then',
                '      search_dir="$parent"',
                '      pat="$base"',
                '    else',
                '      search_dir="$HOME"',
                '      pat="${q#/}"',
                '    fi',
                '  else',
                '    search_dir="$HOME"',
                '    pat="$q"',
                '  fi',
                'fi',
                'if command -v fd >/dev/null 2>&1; then',
                '  fd --color never --hidden --max-results 25 --max-depth 6 -E .git -E .cache -E node_modules -E target -E Cache -E "Code Cache" -E GPUCache -E CachedData -E ".steam_compatdata*" -E .local/share/Trash -- "$pat" "$search_dir" 2>/dev/null',
                'elif [ -n "$pat" ]; then',
                '  find "$search_dir" -mindepth 1 -maxdepth 4 \\( -name .git -o -name node_modules -o -name .cache -o -name target \\) -prune -o -iname "*$pat*" -print 2>/dev/null | head -n 25',
                'else',
                '  find "$search_dir" -mindepth 1 -maxdepth 1 -print 2>/dev/null | head -n 25',
                'fi | while IFS= read -r p; do',
                '  [ -n "$p" ] || continue',
                '  if [ -d "$p" ]; then printf "d\\t%s\\n" "$p"; else printf "f\\t%s\\n" "$p"; fi',
                'done'
            ].join("\n")
            fileSearchProc.command = ["bash", "-c", script, "_", q]
            fileSearchProc.running = true
        }
    }

    Process {
        id: fileSearchProc
        property int activeSeq: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (fileSearchProc.activeSeq !== launcherModule.fileSearchSeq || !launcherModule.expanded || launcherModule.activeMode !== "file") {
                    return
                }
                var home = Quickshell.env("HOME") || ""
                var lines = text.split("\n")
                var items = []
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i]
                    if (!line || line.length < 3 || line.charAt(1) !== "\t") continue
                    var isDir = line.charAt(0) === "d"
                    var fullPath = line.slice(2).replace(/\/+$/, "")
                    if (!fullPath) fullPath = "/"
                    var slash = fullPath.lastIndexOf("/")
                    var name = slash >= 0 ? fullPath.slice(slash + 1) : fullPath
                    if (!name) name = fullPath
                    var displayPath = (home && fullPath.indexOf(home) === 0) ? ("~" + fullPath.slice(home.length)) : fullPath
                    items.push({
                        kind: "file",
                        title: name,
                        subtitle: displayPath,
                        iconSource: "",
                        glyph: Providers.fileIconFor(fullPath, isDir),
                        glyphSize: 18,
                        trailingIcon: isDir ? "󰉋" : "󰅂",
                        actionData: { path: fullPath, isDir: isDir }
                    })
                }
                launcherModule.filteredItems = items.length > 0
                    ? items
                    : [launcherModule.makeInfoItem("No matching files", launcherModule.pendingFileQuery, "󰉋")]
                appList.currentIndex = 0
                appList.positionViewAtBeginning()
            }
        }
    }

    Timer {
        id: windowRefreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (launcherModule.expanded && launcherModule.activeMode === "window") {
                launcherModule.updateResults(searchField.text)
            }
        }
    }

    function toggleLauncher() {
        if (launcherModule.expanded) closeLauncher()
        else openLauncher()
    }

    function openLauncher() {
        if (SharedState.vramSavingMode) return
        launcherModule.expanded = true
        searchField.text = ""
        launcherModule.updateResults("")
        Qt.callLater(function() {
            searchField.forceActiveFocus()
            searchField.selectAll()
        })
    }

    function closeLauncher() {
        launcherModule.expanded = false
    }

    // Keybind trigger: Super+R.
    IpcHandler {
        target: "launcher-" + launcherModule.screenName
        function toggle(): void { launcherModule.toggleLauncher() }
        function open(): void { launcherModule.openLauncher() }
        function close(): void { launcherModule.closeLauncher() }
    }

    BaseCard {
        id: launcherCard
        anchors.fill: parent
        shadowEnabled: false
        clip: launcherModule.activeDragCount === 0
        radius: launcherModule.radius
        hasHeader: true
        headerHeight: launcherModule.expanded ? Theme.cardHeaderHeight : (Theme.moduleHeight - 4)
        frameWidth: launcherModule.height > launcherCard.headerHeight + 1 ? 2 : 0
        frameBottomOpacity: launcherModule.expanded ? 0.25 : 1.0

        Behavior on headerHeight {
            NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
        }
        Behavior on frameBottomOpacity {
            NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic }
        }

        headerBar.clip: launcherModule.activeDragCount === 0

        headerContent: [
            RowLayout {
                id: headerRow
                anchors {
                    fill: parent
                    leftMargin: launcherModule.headerHorizontalMargin
                    rightMargin: launcherModule.headerHorizontalMargin
                }
                spacing: 0

                WorkspacesModule {
                    id: activeWorkspaces
                    expanded: launcherModule.expanded
                    Layout.alignment: Qt.AlignVCenter
                    screenName: launcherModule.screenName
                    displayMode: "monitor"
                    color: "transparent"
                    anchors.topMargin: 0
                    onRequestContextMenu: (winData, globalPos) => launcherModule.requestContextMenu(winData, globalPos)
                    onRequestPreview: (winData, globalPos) => launcherModule.requestPreview(winData, globalPos)
                    onDismissPreview: (address) => launcherModule.dismissPreview(address)
                }

                Item {
                    id: collapsedRow
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: Theme.moduleHeight - 4
                    implicitWidth: menuMouseArea.pressed
                    ? menuText.implicitWidth + 15
                    : menuMouseArea.containsMouse ? menuText.implicitWidth + 25 : menuText.implicitWidth + 20

                    Behavior on implicitWidth {
                        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic}
                    }
                    
                    Text {
                        id: menuText
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "MENU"
                        color: launcherModule.textColor
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.bold: true

                        transformOrigin: Item.Center
                        scale: (launcherModule.expanded || launcherModule.activeDragCount > 0)
                            ? launcherModule.normalScale
                            : (menuMouseArea.pressed
                                ? launcherModule.pressedScale
                                : (menuMouseArea.containsMouse ? launcherModule.hoverScale : launcherModule.normalScale))

                        Behavior on scale {
                            NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutCubic }
                        }
                    }

                    MouseArea {
                        id: menuMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (launcherModule.expanded) {
                                launcherModule.expanded = false
                            } else {
                                launcherModule.openLauncher()
                            }
                        }
                    }
                }

                WorkspacesModule {
                    id: otherWorkspaces
                    expanded: launcherModule.expanded
                    Layout.alignment: Qt.AlignVCenter
                    screenName: launcherModule.screenName
                    displayMode: "other"
                    color: "transparent"
                    anchors.topMargin: 0
                    visible: otherWorkspaces.monitorWorkspaces.others.length > 0 || otherWorkspaces.implicitWidth > 0.5
                    onRequestContextMenu: (winData, globalPos) => launcherModule.requestContextMenu(winData, globalPos)
                    onRequestPreview: (winData, globalPos) => launcherModule.requestPreview(winData, globalPos)
                    onDismissPreview: (address) => launcherModule.dismissPreview(address)
                }

                WorkspacesModule {
                    id: specialWorkspaces
                    expanded: launcherModule.expanded
                    Layout.alignment: Qt.AlignVCenter
                    screenName: launcherModule.screenName
                    displayMode: "special"
                    color: "transparent"
                    anchors.topMargin: 0
                    Layout.leftMargin: (otherWorkspaces.visible && specialWorkspaces.visible) ? 4 : 0
                    visible: specialWorkspaces.monitorWorkspaces.special.length > 0 || specialWorkspaces.implicitWidth > 0.5
                    onRequestContextMenu: (winData, globalPos) => launcherModule.requestContextMenu(winData, globalPos)
                    onRequestPreview: (winData, globalPos) => launcherModule.requestPreview(winData, globalPos)
                    onDismissPreview: (address) => launcherModule.dismissPreview(address)
                }
            }
        ]

        ColumnLayout {
            id: bodyCol
            anchors {
                top: launcherCard.headerBar.bottom
                left: parent.left
                right: parent.right
                topMargin: Theme.cardPadding
                leftMargin: Theme.cardPadding
                rightMargin: Theme.cardPadding
            }
            spacing: launcherModule.padding
            enabled: launcherModule.expanded
            opacity: launcherModule.expanded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.verticalDuration; easing.type: Easing.OutCubic } }

            RowLayout {
                Layout.fillWidth: true
                spacing: launcherModule.padding
            
                ModuleButton {
                    variant: "light"
                    Layout.fillWidth: true
                    implicitHeight: Theme.moduleHeight
                    label: ""
                    textFont: Theme.fontSize + 4
                    cursorShape: Qt.PointingHandCursor

                    radius: Theme.cardButtonRadius
                    border.width: 2

                    onClicked: {
                        launcherModule.expanded = false;
                        launcherModule.toggleWallpaperPicker();
                    }
                }
            
                ModuleButton {
                    variant: "light"
                    Layout.fillWidth: true
                    implicitHeight: Theme.moduleHeight
                    label: "󰌆"
                    textFont: Theme.fontSize + 4
                    cursorShape: Qt.PointingHandCursor

                    radius: Theme.cardButtonRadius
                    border.width: 2
                    
                    onClicked: {
                        launcherModule.expanded = false;
                        launcherModule.toggleBitwardenMenu();
                    }
                }

                ModuleButton {
                    variant: "light"
                    Layout.fillWidth: true
                    implicitHeight: Theme.moduleHeight
                    label: ""
                    textFont: Theme.fontSize + 4
                    cursorShape: Qt.PointingHandCursor

                    radius: Theme.cardButtonRadius
                    border.width: 2

                    onClicked: {
                        launcherModule.expanded = false;
                        launcherModule.toggleClipboardHistory();
                    }
                }

                ModuleButton {
                    variant: launcherModule.isSpecialActive("spotify") ? "dark" : "light"
                    Layout.fillWidth: true
                    implicitHeight: Theme.moduleHeight
                    label: ""
                    textFont: Theme.fontSize + 4
                    cursorShape: Qt.PointingHandCursor

                    radius: Theme.cardButtonRadius
                    border.width: 2

                    onClicked: {
                        launcherModule.expanded = false;
                        specialWorkspaces.toggleSpecial("spotify");
                    }
                }

                ModuleButton {
                    variant: launcherModule.isSpecialActive("messenger") ? "dark" : "light"
                    Layout.fillWidth: true
                    implicitHeight: Theme.moduleHeight
                    label: "󰈎"
                    textFont: Theme.fontSize + 4
                    cursorShape: Qt.PointingHandCursor

                    radius: Theme.cardButtonRadius
                    border.width: 2

                    onClicked: {
                        launcherModule.expanded = false;
                        specialWorkspaces.toggleSpecial("messenger");
                    }
                }
            }

            Rectangle {
                id: appListRect
                Layout.fillWidth: true
                property int visibleItems: launcherModule.filteredItems.length > 0
                    ? Math.min(launcherModule.filteredItems.length, launcherModule.maxVisible)
                    : 0
                implicitHeight: visibleItems > 0
                    ? (visibleItems * Theme.listHeight + (visibleItems - 1) * 5)
                    : 0
                color: "transparent"
                radius: Theme.cardItemRadius
                clip: true
                layer.enabled: appListRect.visible && appListRect.width > 1 && appListRect.height > 1
                layer.smooth: true
                layer.effect: ShaderEffect {
                    fragmentShader: Qt.resolvedUrl("../elements/shaders/rounded_clip.frag.qsb")
                    property vector2d itemSize: Qt.vector2d(appListRect.width, appListRect.height)
                    property vector2d uvScale: Qt.vector2d(1.0, 1.0)
                    property real radius: appListRect.radius
                    property real brightness: 0.0
                    property real contrast: 0.0
                }

                ListView {
                    id: appList
                    anchors.fill: parent
                    model: launcherModule.filteredItems
                    clip: true
                    spacing: 5
                    focus: false
                    delegate: ListButton {
                        required property var modelData
                        required property int index

                        id: appButton
                        width: appList.width
                        height: Theme.listHeight
                        clickable: modelData.kind !== "info"
                        highlighted: modelData.kind !== "info" && index === appList.currentIndex
                        hoverEnabled: false
                        text: modelData.title
                        subtext: modelData.subtitle || ""
                        subtextOnlyWhenLit: modelData.kind === "app"
                        trailingIcon: modelData.trailingIcon || ""

                        iconContent: Item {
                            anchors.fill: parent

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: Theme.moduleHeight - 10
                                source: modelData.iconSource !== "" ? modelData.iconSource : ""
                                visible: modelData.iconSource !== ""
                                scale: appButton.pressed ? 0.92 : (appButton.lit ? 1.08 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.glyph || ""
                                visible: modelData.iconSource === ""
                                color: appButton.iconColor
                                font.family: Theme.font
                                font.pixelSize: modelData.glyphSize || 18
                                font.bold: true
                                scale: appButton.pressed ? 0.92 : (appButton.lit ? 1.08 : 1.0)
                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            }
                        }

                        onEntered: {
                            if (modelData.kind !== "info") {
                                appList.currentIndex = index
                            }
                        }
                        onClicked: launcherModule.activateItem(modelData, false)
                    }
                }
            }

            ModuleButton {
                Layout.fillWidth: true
                Layout.topMargin: - launcherModule.padding
                implicitHeight: Theme.listHeight
                color: "transparent"
                radius: Theme.moduleEdgeRadius
                cursorShape: Qt.PointingHandCursor

                Rectangle {
                    id: modePill
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: launcherModule.activeMode !== "app"
                    height: 26
                    width: modePillText.implicitWidth + 14
                    radius: height / 2
                    color: Qt.rgba(Theme.palette("light").base.r, Theme.palette("light").base.g, Theme.palette("light").base.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(Theme.palette("light").base.r, Theme.palette("light").base.g, Theme.palette("light").base.b, 0.32)

                    Text {
                        id: modePillText
                        anchors.centerIn: parent
                        text: launcherModule.activeModeIcon + " " + launcherModule.activeModeLabel
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Math.round(Theme.fontSize * 0.85)
                        font.bold: true
                    }
                }

                TextInput {
                    id: searchField
                    anchors {
                        fill: parent
                        leftMargin: modePill.visible ? (modePill.width + 18) : 12
                        rightMargin: 12
                    }
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize * 1.3
                    font.bold: true
                    
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter 
                    focus: true

                    // Hide default cursor; replaced by animated underline bar below.
                    cursorDelegate: Item {}

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        
                        width: searchField.text.length > 0 ? searchField.contentWidth + 8 : placeholder.contentWidth + 8
                        height: 2
                        color: Theme.textPrimary 
                        radius: 1 

                        Behavior on width {
                            NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                        }

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: searchField.activeFocus && !SharedState.vramSavingMode
                            
                            NumberAnimation { 
                                to: 0.3
                                duration: 2000
                                easing.type: Easing.InOutSine 
                            }
                            NumberAnimation { 
                                to: 1.0
                                duration: 1000
                                easing.type: Easing.InOutSine 
                            }
                        }
                    }

                    Text {
                        id: placeholder
                        anchors.centerIn: parent
                        text: "search  > / @ ?" 
                        
                        color: launcherModule.textColor
                        opacity: 0.5 
                        font.family: parent.font.family
                        font.pixelSize: parent.font.pixelSize
                        font.bold: true
                        
                        visible: searchField.text.length === 0
                    }
                    onTextEdited: {
                        launcherModule.updateResults(text)
                    }
                    Keys.onEscapePressed: launcherModule.expanded = false
                    Keys.onReturnPressed: (event) => launcherModule.handleReturn(event)
                    Keys.onEnterPressed: (event) => launcherModule.handleReturn(event)
                    Keys.onTabPressed: (event) => {
                        event.accepted = true
                        launcherModule.handleTab()
                    }
                    Keys.onDownPressed: {
                        if (launcherModule.filteredItems.length > 0) {
                            appList.currentIndex = Math.min(
                                launcherModule.filteredItems.length - 1,
                                appList.currentIndex + 1
                            )
                            appList.positionViewAtIndex(appList.currentIndex, ListView.Visible)
                        }
                    }
                    Keys.onUpPressed: {
                        if (appList.currentIndex > 0) {
                            appList.currentIndex = appList.currentIndex - 1
                            appList.positionViewAtIndex(appList.currentIndex, ListView.Visible)
                        } else {
                            appList.currentIndex = 0
                        }
                    }
                }
            }
        }
    }
}
