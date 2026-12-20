pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Networking
import Quickshell.Bluetooth

import "../elements"

Item {
    id: root

    SystemClock {
        id: sysClock
        enabled: !SharedState.vramSavingMode
        precision: SystemClock.Seconds
    }

    readonly property date currentDate: sysClock.date
    readonly property string hours: Qt.formatDateTime(sysClock.date, "HH")
    readonly property string minutes: Qt.formatDateTime(sysClock.date, "mm")
    readonly property string seconds: Qt.formatDateTime(sysClock.date, "ss")
    readonly property string date: Qt.formatDateTime(sysClock.date, "MMM d")
    readonly property string todayDate: Qt.formatDateTime(sysClock.date, "yyyy-MM-dd")

    property var sortedDesktopEntries: []
    property var _rawDesktopEntries: []
    property var _desktopById: ({})
    property var _desktopByName: ({})
    property var _iconCache: ({})
    property var _steamCache: ({})
    property var _steamPending: ({})
    property var _steamQueue: []
    property int steamIconRev: 0

    function rebuildDesktopIndex() {
        var vals = (DesktopEntries && DesktopEntries.applications && DesktopEntries.applications.values)
            ? DesktopEntries.applications.values
            : []
        var raw = []
        var byId = {}
        var byName = {}
        for (var i = 0; i < vals.length; ++i) {
            var e = vals[i]
            if (!e) continue
            raw.push(e)
            if (e.id) byId[e.id.toLowerCase()] = e
            if (e.name) byName[e.name.toLowerCase()] = e
        }
        var sorted = raw.slice()
        sorted.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "")
        })
        root._rawDesktopEntries = raw
        root._desktopById = byId
        root._desktopByName = byName
        root.sortedDesktopEntries = sorted
        root._iconCache = {}
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            root.rebuildDesktopIndex()
        }
    }

    function _pumpSteamQueue() {
        if (steamIconProc.running || root._steamQueue.length === 0) return
        var nextId = root._steamQueue.shift()
        steamIconProc.activeId = nextId
        steamIconProc.command = [
            "bash",
            Quickshell.env("HOME") + "/.config/quickshell/scripts/SteamIcon/SteamIconSearch.sh",
            Quickshell.env("HOME") + "/.steam/root/appcache/librarycache/" + nextId
        ]
        steamIconProc.running = true
    }

    function _enqueueSteamIcon(steamId) {
        if (!steamId || root._steamCache[steamId] !== undefined || root._steamPending[steamId]) return
        root._steamPending[steamId] = true
        root._steamQueue.push(steamId)
        Qt.callLater(root._pumpSteamQueue)
    }

    Process {
        id: steamIconProc
        property string activeId: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var id = steamIconProc.activeId
                var out = text.trim()
                if (id !== "") {
                    root._steamCache[id] = out !== "" ? out : Quickshell.iconPath("steam")
                    delete root._steamPending[id]
                    root.steamIconRev++
                }
            }
        }
        onExited: (code, status) => {
            var id = steamIconProc.activeId
            if (id !== "" && root._steamCache[id] === undefined) {
                root._steamCache[id] = Quickshell.iconPath("steam")
                delete root._steamPending[id]
                root.steamIconRev++
            }
            steamIconProc.activeId = ""
            root._pumpSteamQueue()
        }
    }

    function resolveWindowIcon(appId, title) {
        if (!appId || appId === "") return ""
        var appLower = appId.toLowerCase()
        if (appLower.indexOf("steam_app_") === 0) {
            var _rev = root.steamIconRev
            void(_rev)
            var sid = appId.substring(10)
            if (root._steamCache[sid] !== undefined) {
                return root._steamCache[sid]
            }
            root._enqueueSteamIcon(sid)
            return Quickshell.iconPath("steam")
        }

        // Reference sortedDesktopEntries so callers re-evaluate after index rebuilds.
        var entries = root._rawDesktopEntries
        var _sortedRef = root.sortedDesktopEntries
        void(_sortedRef)

        var t = title || ""
        var cacheKey = appLower + "\0" + t.toLowerCase()
        if (root._iconCache[cacheKey] !== undefined) {
            return root._iconCache[cacheKey]
        }

        var resolved = ""
        if (appLower.indexOf("minecraft") >= 0) {
            resolved = Quickshell.iconPath("minecraft")
        } else {
            var exactId = root._desktopById[appLower] || root._desktopById[appLower + ".desktop"]
            if (exactId) {
                resolved = Quickshell.iconPath(exactId.icon !== "" ? exactId.icon : appId)
            }
        }

        if (resolved === "") {
            for (var i = 0; i < entries.length; i++) {
                var entryId = entries[i].id.toLowerCase()
                if (entryId === appLower || entryId === appLower + ".desktop" || entryId.indexOf(appLower) >= 0) {
                    resolved = Quickshell.iconPath(entries[i].icon !== "" ? entries[i].icon : appId)
                    break
                }
            }
        }

        if (resolved === "") {
            var exactName = root._desktopByName[appLower]
            if (exactName) {
                resolved = Quickshell.iconPath(exactName.icon !== "" ? exactName.icon : appId)
            } else {
                for (var j = 0; j < entries.length; j++) {
                    var en = entries[j].name.toLowerCase()
                    if (en === appLower || en.indexOf(appLower) >= 0) {
                        resolved = Quickshell.iconPath(entries[j].icon !== "" ? entries[j].icon : appId)
                        break
                    }
                }
            }
        }

        if (resolved === "" && t !== "") {
            var titleLower = t.toLowerCase()
            if (titleLower.indexOf("teams") >= 0) {
                resolved = Quickshell.iconPath("teams-for-linux")
            } else if (titleLower.indexOf("minecraft") >= 0) {
                resolved = Quickshell.iconPath("minecraft")
            } else {
                for (var k = 0; k < entries.length; k++) {
                    var entryName = entries[k].name.toLowerCase()
                    if (titleLower.indexOf(entryName) >= 0 || entryName.indexOf(titleLower) >= 0) {
                        resolved = Quickshell.iconPath(entries[k].icon !== "" ? entries[k].icon : appId)
                        break
                    }
                }
            }
        }

        if (resolved === "") {
            resolved = Quickshell.iconPath(appId)
        }

        root._iconCache[cacheKey] = resolved
        return resolved
    }

    property var activeSpecialWorkspaces: ({})

    Process {
        id: monitorsInitProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = JSON.parse(text.trim())
                    var newState = {}
                    for (var i = 0; i < out.length; i++) {
                        if (out[i].specialWorkspace && out[i].specialWorkspace.name !== "") {
                            newState[out[i].name] = out[i].specialWorkspace.name
                        }
                    }
                    root.activeSpecialWorkspaces = newState
                } catch (e) {}
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial") {
                var parts = event.data.split(",")
                var ws = parts[0]
                var mon = parts.length > 1 ? parts[1] : ""
                var newState = Object.assign({}, root.activeSpecialWorkspaces)
                if (ws === "") {
                    delete newState[mon]
                } else {
                    newState[mon] = ws.indexOf("special:") === 0 ? ws : "special:" + ws
                }
                root.activeSpecialWorkspaces = newState
            }
        }
    }

    function isSpecialActive(specName) {
        if (!specName) return false
        var fullName = specName.indexOf("special:") === 0 ? specName : ("special:" + specName)
        for (var mon in root.activeSpecialWorkspaces) {
            if (root.activeSpecialWorkspaces[mon] === fullName) {
                return true
            }
        }
        return false
    }

    function toggleSpecial(specName, screenName) {
        var fullName = specName.indexOf("special:") === 0 ? specName : ("special:" + specName)
        var targetName = specName.indexOf("special:") === 0 ? specName.substring(8) : specName
        var activeOn = ""
        for (var mon in root.activeSpecialWorkspaces) {
            if (root.activeSpecialWorkspaces[mon] === fullName) {
                activeOn = mon
                break
            }
        }

        if (activeOn !== "") {
            Hyprland.dispatch("hl.dsp.focus({ monitor = '" + activeOn + "' })")
            Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + targetName + "')")
        } else {
            if (screenName && screenName !== "") {
                Hyprland.dispatch("hl.dsp.focus({ monitor = '" + screenName + "' })")
            }
            Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + targetName + "')")
        }
    }

    readonly property var pwAudio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
    readonly property var pwSourceAudio: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
    readonly property bool audioMuted: pwAudio ? pwAudio.muted : false
    readonly property real audioVolume: pwAudio ? pwAudio.volume : 0.0

    ListModel { id: sinksListModel }
    ListModel { id: sourcesListModel }

    readonly property alias sinksModel: sinksListModel
    readonly property alias sourcesModel: sourcesListModel

    function getAudioNode(nodeId) {
        if (!Pipewire || !Pipewire.nodes || !Pipewire.nodes.values) return null
        var vals = Pipewire.nodes.values
        for (var i = 0; i < vals.length; ++i) {
            if (vals[i] && vals[i].id === nodeId) return vals[i]
        }
        return null
    }

    PwObjectTracker {
        objects: {
            var arr = [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
            if (Pipewire && Pipewire.nodes && Pipewire.nodes.values) {
                for (var i = 0; i < Pipewire.nodes.values.length; ++i) {
                    var n = Pipewire.nodes.values[i]
                    if (n && (n.isSink || (n.properties && n.properties["media.class"] === "Audio/Sink"))) {
                        arr.push(n)
                    }
                }
            }
            return arr
        }
    }

    function updateAudioDevices() {
        sinksListModel.clear()
        sourcesListModel.clear()

        var defaultSink = (Pipewire && Pipewire.defaultAudioSink) ? Pipewire.defaultAudioSink : null
        var defaultSource = (Pipewire && Pipewire.defaultAudioSource) ? Pipewire.defaultAudioSource : null

        if (Pipewire && Pipewire.nodes && Pipewire.nodes.values) {
            var vals = Pipewire.nodes.values
            for (var i = 0; i < vals.length; ++i) {
                var n = vals[i]
                if (!n || n.isStream) continue

                var p = n.properties || {}
                var mediaClass = p["media.class"] || ""
                var desc = (n.description && n.description.length) ? n.description : ((n.nickname && n.nickname.length) ? n.nickname : n.name)

                // Skip monitor sources.
                if (n.name && n.name.indexOf(".monitor") !== -1) continue

                if (n.isSink || mediaClass === "Audio/Sink") {
                    if (!desc) desc = "sink:" + (n.id !== undefined ? n.id : i)

                    var sinkIconStr = ""
                    var sinkTypeInfo = ((p["device.form_factor"] || "") + " " + (p["device.icon_name"] || "") + " " + (p["device.bus"] || "") + " " + desc).toLowerCase()

                    if (sinkTypeInfo.includes("headset") || sinkTypeInfo.includes("headphone") || sinkTypeInfo.includes("hyperx")) sinkIconStr = ""
                    else if (sinkTypeInfo.includes("bluetooth") || sinkTypeInfo.includes("bluez")) sinkIconStr = ""
                    else if (sinkTypeInfo.includes("hdmi") || sinkTypeInfo.includes("displayport")) sinkIconStr = "󰽟"
                    else if (sinkTypeInfo.includes("iec958") || sinkTypeInfo.includes("speaker")) sinkIconStr = "󰓃"
                    else if (sinkTypeInfo.includes("usb")) sinkIconStr = "󰟀"

                    var sinkActive = false
                    if (defaultSink) {
                        if ((defaultSink.name && n.name && defaultSink.name === n.name) || (defaultSink.id !== undefined && n.id !== undefined && defaultSink.id === n.id)) {
                            sinkActive = true
                        }
                    }
                    sinksListModel.append({ "name": desc, "active": sinkActive, "id": n.id, "icon": sinkIconStr })
                } else if (mediaClass === "Audio/Source" || mediaClass.indexOf("Source") !== -1 || (!n.isSink && n.audio !== null)) {
                    if (!desc) desc = "source:" + (n.id !== undefined ? n.id : i)

                    var srcIconStr = ""
                    var srcTypeInfo = ((p["device.form_factor"] || "") + " " + (p["device.icon_name"] || "") + " " + (p["device.bus"] || "") + " " + desc).toLowerCase()

                    if (srcTypeInfo.includes("headset") || srcTypeInfo.includes("headphone") || srcTypeInfo.includes("hyperx")) srcIconStr = "󰋎"
                    else if (srcTypeInfo.includes("bluetooth") || srcTypeInfo.includes("bluez")) srcIconStr = ""
                    else if (srcTypeInfo.includes("usb")) srcIconStr = "󰍬"

                    var srcActive = false
                    if (defaultSource) {
                        if ((defaultSource.name && n.name && defaultSource.name === n.name) || (defaultSource.id !== undefined && n.id !== undefined && defaultSource.id === n.id)) {
                            srcActive = true
                        }
                    }
                    sourcesListModel.append({ "name": desc, "active": srcActive, "id": n.id, "icon": srcIconStr })
                }
            }
        }
    }

    Connections {
        target: Pipewire
        function onReadyChanged() { root.updateAudioDevices() }
    }

    Connections {
        target: Pipewire.nodes
        function onObjectInsertedPost() { root.updateAudioDevices() }
        function onObjectRemovedPost() { root.updateAudioDevices() }
    }

    property string titleText: "Nothing playing"
    property string authorText: "Unknown artist"
    property string albumText: ""
    property string playPauseIcon: ""

    property var currentPlayer: null
    property var manualPlayerOverride: null
    property int playerCount: 0
    property int currentPlayerIndex: -1
    property var playersList: []
    readonly property bool hasPlayer: currentPlayer !== null

    property bool _optimisticPlaying: false
    property bool _hasOptimisticPlaying: false
    readonly property bool isMediaPlaying: _hasOptimisticPlaying
        ? _optimisticPlaying
        : (currentPlayer ? currentPlayer.isPlaying : false)

    property real currentPosition: 0
    property real trackLength: 0
    property bool scrubbing: false
    property int nowPlayingExpandedCount: 0

    readonly property bool canPrev: currentPlayer && currentPlayer.canGoPrevious !== false
    readonly property bool canNext: currentPlayer && currentPlayer.canGoNext !== false
    readonly property bool canSeek: currentPlayer && (currentPlayer.canSeek || currentPlayer.positionSupported) && trackLength > 0

    function registerNowPlayingExpanded() {
        nowPlayingExpandedCount++
    }

    function unregisterNowPlayingExpanded() {
        nowPlayingExpandedCount = Math.max(0, nowPlayingExpandedCount - 1)
    }

    Image {
        id: activeArtDetector
        visible: false
        asynchronous: true
        sourceSize.width: 560
        source: (root.currentPlayer && root.currentPlayer.trackArtUrl) ? root.currentPlayer.trackArtUrl : ""
        onStatusChanged: root._updateCachedAspect()
        onImplicitWidthChanged: root._updateCachedAspect()
        onImplicitHeightChanged: root._updateCachedAspect()
    }

    property real _cachedAspect: 1.0
    readonly property bool artReady: activeArtDetector.status === Image.Ready && activeArtDetector.implicitWidth > 0 && activeArtDetector.implicitHeight > 0
    readonly property real artAspect: {
        if (!currentPlayer || !currentPlayer.trackArtUrl) return 1.0
        if (artReady) {
            return Math.max(0.65, Math.min(2.8, activeArtDetector.implicitWidth / activeArtDetector.implicitHeight))
        }
        return _cachedAspect
    }

    function _updateCachedAspect() {
        if (!currentPlayer || !currentPlayer.trackArtUrl) {
            _cachedAspect = 1.0
        } else if (activeArtDetector.status === Image.Ready && activeArtDetector.implicitWidth > 0 && activeArtDetector.implicitHeight > 0) {
            _cachedAspect = Math.max(0.65, Math.min(2.8, activeArtDetector.implicitWidth / activeArtDetector.implicitHeight))
        }
    }

    function playersListEqual(a, b) {
        if (!a || !b) return false
        if (a.length !== b.length) return false
        for (var i = 0; i < a.length; i++) {
            if (a[i] !== b[i]) return false
        }
        return true
    }

    function resetPlayerState() {
        currentPlayer = null
        manualPlayerOverride = null
        playerCount = 0
        currentPlayerIndex = -1
        playersList = []
        titleText = "Nothing playing"
        authorText = "Unknown artist"
        albumText = ""
        playPauseIcon = ""
        currentPosition = 0
        trackLength = 0
        scrubbing = false
        _hasOptimisticPlaying = false
    }

    function updateFromPlayer() {
        if (!currentPlayer) {
            resetPlayerState()
            return
        }
        _hasOptimisticPlaying = false
        playPauseIcon = currentPlayer.isPlaying ? "" : ""
        titleText = (currentPlayer.trackTitle || "").trim() || "Nothing playing"
        authorText = (currentPlayer.trackArtist || "").trim() || "Unknown artist"
        albumText = (currentPlayer.trackAlbum || "").trim()
        trackLength = currentPlayer.length || 0
        if (!scrubbing) {
            currentPosition = currentPlayer.position || 0
        }
    }

    function pickPlayer() {
        if (!Mpris || !Mpris.players) { resetPlayerState(); return }

        var raw = []
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i]
            if (p) raw.push(p)
        }

        // Collect titles from players with art or artist metadata to filter bare duplicates.
        var realTitles = []
        for (var ri = 0; ri < raw.length; ri++) {
            if (raw[ri].trackArtUrl || (raw[ri].trackArtist || "").trim())
                realTitles.push((raw[ri].trackTitle || "").trim())
        }

        var players = []
        for (var fi = 0; fi < raw.length; fi++) {
            var fp = raw[fi]
            if (fp.trackArtUrl || (fp.trackArtist || "").trim()) {
                players.push(fp)
                continue
            }
            var fTitle = (fp.trackTitle || "").trim()
            var dominated = false
            if (fTitle) {
                for (var r = 0; r < realTitles.length; r++) {
                    if (realTitles[r] && (fTitle.indexOf(realTitles[r]) !== -1 || realTitles[r].indexOf(fTitle) !== -1)) {
                        dominated = true
                        break
                    }
                }
            }
            if (!dominated) players.push(fp)
        }

        if (players.length === 0) { resetPlayerState(); return }

        if (!playersListEqual(playersList, players)) {
            playersList = players
        }
        playerCount = players.length

        if (manualPlayerOverride) {
            var found = false
            for (var j = 0; j < players.length; j++) {
                if (players[j] === manualPlayerOverride) { found = true; break }
            }
            if (!found) manualPlayerOverride = null
        }

        // Priority: manual override > first playing > first listed.
        var pick = null
        if (manualPlayerOverride) {
            pick = manualPlayerOverride
        } else {
            for (var k = 0; k < players.length; k++) {
                if (players[k].isPlaying) { pick = players[k]; break }
                if (!pick) pick = players[k]
            }
        }

        currentPlayer = pick
        _updateCachedAspect()
        updateFromPlayer()

        var nextIdx = -1
        for (var ci = 0; ci < players.length; ci++) {
            if (players[ci] === pick) {
                nextIdx = ci
                break
            }
        }
        currentPlayerIndex = nextIdx
    }

    function selectPlayer(player) {
        if (!player || manualPlayerOverride === player) return
        manualPlayerOverride = player
        pickPlayer()
    }

    function selectPlayerByIndex(idx) {
        if (idx < 0 || idx >= playersList.length) return
        selectPlayer(playersList[idx])
    }

    function stepPlayer(direction) {
        if (playerCount <= 1 || currentPlayerIndex < 0) return
        var nextIdx = currentPlayerIndex + (direction < 0 ? -1 : 1)
        if (nextIdx < 0 || nextIdx >= playerCount) return
        selectPlayerByIndex(nextIdx)
    }

    function seekTo(pos) {
        currentPosition = pos
    }

    function commitSeek(pos) {
        currentPosition = pos
        if (currentPlayer && (currentPlayer.canSeek || currentPlayer.positionSupported)) {
            currentPlayer.position = pos
        }
        scrubbing = false
    }

    function doTogglePlay() {
        if (!currentPlayer) return
        var willPlay = !isMediaPlaying
        _hasOptimisticPlaying = true
        _optimisticPlaying = willPlay
        playPauseIcon = willPlay ? "" : ""

        if (currentPlayer.canTogglePlaying || currentPlayer.togglePlaying) {
            currentPlayer.togglePlaying()
        } else if (currentPlayer.isPlaying && (currentPlayer.canPause || currentPlayer.pause)) {
            currentPlayer.pause()
        } else if (!currentPlayer.isPlaying && (currentPlayer.canPlay || currentPlayer.play)) {
            currentPlayer.play()
        }
    }

    function doPrevious() {
        if (!currentPlayer) return
        if (currentPlayer.canGoPrevious !== false && currentPlayer.previous) {
            currentPlayer.previous()
        }
    }

    function doNext() {
        if (!currentPlayer) return
        if (currentPlayer.canGoNext !== false && currentPlayer.next) {
            currentPlayer.next()
        }
    }

    function doStop() {
        if (!currentPlayer) return
        if (currentPlayer.stop) {
            currentPlayer.stop()
            _hasOptimisticPlaying = true
            _optimisticPlaying = false
            playPauseIcon = ""
        }
    }

    Connections {
        target: Mpris.players
        function onValuesChanged() {
            root.pickPlayer()
        }
    }

    Connections {
        target: root.currentPlayer
        function onIsPlayingChanged() { root.updateFromPlayer() }
        function onPlaybackStateChanged() { root.updateFromPlayer() }
        function onTrackTitleChanged() { root.updateFromPlayer() }
        function onTrackArtistChanged() { root.updateFromPlayer() }
        function onTrackAlbumChanged() { root.updateFromPlayer() }
        function onTrackArtUrlChanged() { root.updateFromPlayer() }
        function onLengthChanged() {
            if (root.currentPlayer) {
                root.trackLength = root.currentPlayer.length || 0
            }
        }
        function onPositionChanged() {
            if (root.currentPlayer && !root.scrubbing) {
                root.currentPosition = root.currentPlayer.position || 0
            }
        }
    }

    Timer {
        id: positionTimer
        interval: root.nowPlayingExpandedCount > 0 ? 250 : 1000
        running: !SharedState.vramSavingMode && root.currentPlayer !== null && root.currentPlayer.isPlaying
        repeat: true
        onTriggered: {
            if (!root.scrubbing && root.currentPlayer && root.currentPlayer.positionSupported) {
                root.currentPosition = root.currentPlayer.position || 0
            }
        }
    }

    // Fallback poll for players that do not emit D-Bus property signals.
    Timer {
        id: mprisFallbackTimer
        interval: 1000
        running: !SharedState.vramSavingMode
        repeat: true
        onTriggered: root.pickPlayer()
    }

    property string netIcon: "󰈀"
    property string netName: "..."
    property string netState: "unknown"
    property color netColor: Theme.textPrimary

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btPowered: btAdapter ? btAdapter.enabled : false
    readonly property var btDevices: btAdapter ? btAdapter.devices : null
    property color btColor: root.btPowered ? Theme.statusBlue : Theme.statusDisabled
    property bool btDevicesConnected: false
    readonly property string btIcon: root.btPowered ? (btDevicesConnected ? "󰂱" : "󰂯") : "󰂲"

    onBtPoweredChanged: {
        if (btPowered && btAdapter) {
            try { btAdapter.pairable = true } catch (e) {}
        }
    }

    function updateBtStatus() {
        var anyConnected = false
        for (var i = 0; i < deviceTracker.count; ++i) {
            var trackerObj = deviceTracker.objectAt(i)
            if (trackerObj && trackerObj.isDeviceConnected) {
                anyConnected = true
                break
            }
        }
        btDevicesConnected = anyConnected
    }

    // Track Bluetooth device connection state changes without visual delegates.
    Instantiator {
        id: deviceTracker
        model: root.btDevices ? root.btDevices : []
        delegate: QtObject {
            required property var modelData
            property bool isDeviceConnected: modelData && modelData.connected === true
            onIsDeviceConnectedChanged: root.updateBtStatus()
            Component.onCompleted: root.updateBtStatus()
            Component.onDestruction: root.updateBtStatus()
        }
    }

    property bool phoneConnected: false
    property bool phonePaired: false
    property string phoneDeviceId: ""
    property string phoneName: "Pixel 8"
    property string phoneType: "phone"
    property string phoneProvider: "LAN"
    property string phoneIp: ""
    property bool phoneBatteryAvailable: false
    property int phoneBatteryPercent: -1
    property bool phoneCharging: false
    property int phoneSignalStrength: -1
    property string phoneNetworkType: "Cellular"
    property bool phonePollingActive: false
    property string phoneActionStatus: ""
    readonly property string phoneBatteryPercentLabel: phoneBatteryPercent >= 0 ? (phoneBatteryPercent + "%") : "--"

    property bool mouseBatteryAvailable: false
    property int mouseBatteryPercent: -1
    property string mouseBatteryLabel: "Keychron M6S"
    property string mouseBatteryState: "not available"
    readonly property string mouseBatteryPercentLabel: mouseBatteryPercent + "%"
    property string mouseStatus: "disconnected"
    property bool mouseCharging: false
    property bool mousePollingActive: false

    function updateNetworkStatus() {
        var devs = (Networking.devices && Networking.devices.values) ? Networking.devices.values : []
        var bestDev = null
        var bestNet = null

        for (var i = 0; i < devs.length; i++) {
            var d = devs[i]
            if (d && d.connected) {
                bestDev = d
                // DeviceType.Wifi = 1, DeviceType.Wired = 2.
                if (d.type === DeviceType.Wifi || d.type === 1) {
                    var nets = (d.networks && d.networks.values) ? d.networks.values : []
                    for (var j = 0; j < nets.length; j++) {
                        var net = nets[j]
                        if (net && net.connected) {
                            bestNet = net
                            break
                        }
                    }
                } else if (d.type === DeviceType.Wired || d.type === 2) {
                    bestNet = null
                }
                if (bestNet) break
            }
        }

        if (bestDev) {
            root.netName = bestNet ? bestNet.name : ((bestDev.type === DeviceType.Wired || bestDev.type === 2) ? "Ethernet" : bestDev.name)
            root.netState = "connected"
            root.netColor = Theme.statusGreen
            if (bestDev.type === DeviceType.Wifi || bestDev.type === 1) {
                root.netIcon = "󰤨"
            } else if (bestDev.type === DeviceType.Wired || bestDev.type === 2) {
                root.netIcon = "󰈀"
            } else {
                root.netIcon = "󰈂"
            }
        } else {
            root.netName = "Disconnected"
            root.netState = "disconnected"
            root.netIcon = "󰈂"
            root.netColor = Theme.statusRed
        }
    }

    Timer {
        interval: 2000
        running: !SharedState.vramSavingMode
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateNetworkStatus()
    }

    Process {
        id: netOpen
        command: ["bash", "-c", "nm-connection-editor || gnome-control-center network || true"]
    }

    Process {
        id: btOpen
        command: ["bash", "-c", " overskride || blueman-manager || gnome-control-center bluetooth || true"]
    }

    function openNetworkSettings() {
        netOpen.running = true
    }

    function openBluetoothSettings() {
        btOpen.running = true
    }

    Process {
        id: mousePollProcess
        command: ["sh", "-c", "mouse_monitor poll || ~/.nix-profile/bin/mouse_monitor poll"]
        onRunningChanged: {
            if (!running) {
                root.mousePollingActive = false
                peripheralsFile.reload()
                root.updatePeripherals()
            }
        }
    }

    Timer {
        id: mousePollSafetyTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (root.mousePollingActive) {
                root.mousePollingActive = false
                peripheralsFile.reload()
                root.updatePeripherals()
            }
        }
    }

    function triggerMousePoll() {
        if (mousePollingActive) return
        mousePollingActive = true
        mousePollSafetyTimer.restart()
        mousePollProcess.running = true
    }

    FileView {
        id: peripheralsFile
        path: "/tmp/mouse_state.json"
        blockLoading: false
        watchChanges: true
        onLoaded: root.updatePeripherals()
        onFileChanged: peripheralsFile.reload()
        onTextChanged: root.updatePeripherals()
    }

    property real _mouseUpdatedSec: 0

    function updateMouseTimeAgo() {
        if (!root.mouseBatteryAvailable) return
        var updatedSec = root._mouseUpdatedSec
        if (!updatedSec || isNaN(updatedSec) || updatedSec <= 0) {
            root.mouseBatteryState = "recently"
            return
        }
        var diffMins = Math.floor((Date.now() - (updatedSec * 1000)) / 60000)
        if (diffMins <= 0) {
            root.mouseBatteryState = "just now"
            return
        }
        var days = Math.floor(diffMins / 1440)
        var hours = Math.floor((diffMins % 1440) / 60)
        var mins = diffMins % 60
        var timeAgo = ""
        if (days > 0) timeAgo += days + "d "
        if (hours > 0) timeAgo += hours + "h "
        if (mins > 0 || (days === 0 && hours === 0)) timeAgo += mins + "m "
        root.mouseBatteryState = timeAgo + "ago"
    }

    function updatePeripherals() {
        var txt = peripheralsFile.text()
        if (!txt || txt.trim() === "") {
            root.mouseBatteryAvailable = false
            root.mouseBatteryPercent = -1
            root._mouseUpdatedSec = 0
            root.mouseBatteryState = "not available"
            return
        }

        try {
            var data = JSON.parse(txt)
            root.mouseBatteryLabel = data.name ? data.name : "Keychron M6S"
            if (data.battery !== undefined && data.battery !== null && data.battery >= 0) {
                root.mouseBatteryAvailable = true
                root.mouseBatteryPercent = data.battery
                root._mouseUpdatedSec = (data.updated && !isNaN(data.updated)) ? data.updated : 0
                root.updateMouseTimeAgo()
            } else {
                root.mouseBatteryAvailable = false
                root.mouseBatteryPercent = -1
                root._mouseUpdatedSec = 0
                root.mouseBatteryState = "Disconnected"
            }
            root.mouseStatus = data.status || (root.mouseBatteryAvailable ? "connected" : "disconnected")
            root.mouseCharging = !!data.charging
        } catch (e) {
            root.mouseBatteryAvailable = false
            root.mouseBatteryPercent = -1
            root._mouseUpdatedSec = 0
            root.mouseBatteryState = "not available"
            root.mouseStatus = "disconnected"
            root.mouseCharging = false
        }
    }

    Timer {
        id: mouseTimeAgoTimer
        interval: 60000
        running: !SharedState.vramSavingMode && root.mouseBatteryAvailable && root._mouseUpdatedSec > 0
        repeat: true
        onTriggered: root.updateMouseTimeAgo()
    }

    readonly property string _phoneBinCmd: "if [ -x \"$HOME/.config/quickshell/scripts/peripherial_monitor/target/release/phone_monitor\" ]; then exec \"$HOME/.config/quickshell/scripts/peripherial_monitor/target/release/phone_monitor\" \"$@\"; else exec phone_monitor \"$@\"; fi"

    function ensurePhoneDaemon() {
        Quickshell.execDetached([
            "sh", "-c",
            "pgrep -x phone_monitor >/dev/null && exit 0; " +
            "if [ -x \"$HOME/.config/quickshell/scripts/peripherial_monitor/target/release/phone_monitor\" ]; then " +
            "exec \"$HOME/.config/quickshell/scripts/peripherial_monitor/target/release/phone_monitor\" daemon; " +
            "else exec phone_monitor daemon; fi"
        ])
    }

    FileView {
        id: phoneStateFile
        path: "/tmp/phone_state.json"
        blockLoading: false
        watchChanges: true
        onLoaded: root.applyPhoneData(phoneStateFile.text())
        onFileChanged: phoneStateFile.reload()
        onTextChanged: root.applyPhoneData(phoneStateFile.text())
    }

    Process {
        id: phonePollProcess
        command: ["sh", "-c", root._phoneBinCmd, "--", "poll"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.phonePollingActive = false
                root.applyPhoneData(text)
            }
        }
    }

    Process {
        id: phoneRingProc
        command: ["sh", "-c", root._phoneBinCmd, "--", "ring"]
    }

    Process {
        id: phoneBrowseProc
        command: ["sh", "-c", root._phoneBinCmd, "--", "browse"]
    }

    Process {
        id: phonePingProc
        command: ["sh", "-c", root._phoneBinCmd, "--", "ping"]
    }

    Process {
        id: phoneAppProc
        command: ["sh", "-c", root._phoneBinCmd, "--", "app"]
    }

    Timer {
        id: phoneFeedbackResetTimer
        interval: 2500
        repeat: false
        onTriggered: root.phoneActionStatus = ""
    }

    function triggerRing() {
        phoneActionStatus = "Ringing phone..."
        phoneFeedbackResetTimer.restart()
        phoneRingProc.running = true
    }

    function triggerBrowse() {
        phoneActionStatus = "Opening files..."
        phoneFeedbackResetTimer.restart()
        phoneBrowseProc.running = true
    }

    function triggerPing() {
        phoneActionStatus = "Ping sent!"
        phoneFeedbackResetTimer.restart()
        phonePingProc.running = true
    }

    function triggerPhoneApp() {
        phoneAppProc.running = true
    }

    function triggerPhonePoll() {
        if (phonePollingActive || phonePollProcess.running) return
        phonePollingActive = true
        phonePollProcess.running = true
    }

    function applyPhoneData(rawText) {
        if (!rawText || rawText.trim() === "") return
        try {
            var data = JSON.parse(rawText.trim())
            root.phoneConnected = !!data.connected
            root.phoneDeviceId = data.deviceId || ""
            root.phoneName = data.name || "Phone"
            root.phoneIp = data.ip || ""

            if (data.battery && data.battery.available) {
                root.phoneBatteryAvailable = true
                root.phoneBatteryPercent = data.battery.level
                root.phoneCharging = !!data.battery.charging
            } else {
                root.phoneBatteryAvailable = false
                root.phoneBatteryPercent = -1
                root.phoneCharging = false
            }

            if (data.cellular) {
                root.phoneSignalStrength = (data.cellular.signal !== undefined) ? data.cellular.signal : -1
            } else {
                root.phoneSignalStrength = -1
            }
        } catch (e) {
            console.warn("Failed to parse phone json:", e)
        }
    }

    Connections {
        target: SharedState
        function onVramSavingModeChanged() {
            if (!SharedState.vramSavingMode) {
                root.pickPlayer()
                root.updateNetworkStatus()
                peripheralsFile.reload()
                root.updatePeripherals()
                root.ensurePhoneDaemon()
                phoneStateFile.reload()
            }
        }
    }

    Component.onCompleted: {
        root.rebuildDesktopIndex()
        monitorsInitProc.running = true
        root.updateAudioDevices()
        root.pickPlayer()
        root.updateNetworkStatus()
        root.updatePeripherals()
        root.ensurePhoneDaemon()
        phoneStateFile.reload()
        if (btAdapter && btPowered) {
            try { btAdapter.pairable = true } catch (e) {}
        }
    }
}
