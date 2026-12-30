pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications as Notif

import "../elements"

Item {
    id: root

    property bool vramSavingMode: false
    property bool _restoreHyprpaperOnExit: false

    function _startHyprpaper() {
        Quickshell.execDetached([
            "bash", "-c",
            "if ! pgrep -x hyprpaper >/dev/null; then " +
            "if [ -s \"$HOME/.config/hypr/hyprpaper.conf\" ]; then " +
            "exec hyprpaper >/dev/null 2>&1; " +
            "else " +
            "exec \"$HOME/.config/quickshell/scripts/WallpaperSetup/init-hyprpaper.sh\" >/dev/null 2>&1; " +
            "fi; fi"
        ])
    }

    function enterVramSavingMode() {
        if (root.vramSavingMode) return
        root.closeActiveModule()
        root.vramSavingMode = true
        vramGcTimer.restart()
        if (!hyprpaperStopProc.running) {
            hyprpaperStopProc.running = true
        }
    }

    function exitVramSavingMode() {
        if (!root.vramSavingMode) return
        vramGcTimer.stop()
        root.vramSavingMode = false
        root.refreshLightStatus()
        if (!hyprpaperStopProc.running && root._restoreHyprpaperOnExit) {
            root._restoreHyprpaperOnExit = false
            root._startHyprpaper()
        }
    }

    function setVramSavingMode(enabled) {
        if (enabled) root.enterVramSavingMode()
        else root.exitVramSavingMode()
    }

    function toggleVramSavingMode() {
        root.setVramSavingMode(!root.vramSavingMode)
    }

    Timer {
        id: vramGcTimer
        interval: 100
        repeat: false
        onTriggered: gc()
    }

    Process {
        id: hyprpaperStopProc
        command: [
            "bash", "-c",
            "pkill -x hyprpaper || exit 1; " +
            "for _ in $(seq 1 50); do pgrep -x hyprpaper >/dev/null || exit 0; sleep 0.02; done"
        ]
        onExited: (code, status) => {
            if (code === 0) {
                if (root.vramSavingMode) {
                    root._restoreHyprpaperOnExit = true
                } else {
                    root._restoreHyprpaperOnExit = false
                    root._startHyprpaper()
                }
            } else if (!root.vramSavingMode && root._restoreHyprpaperOnExit) {
                root._restoreHyprpaperOnExit = false
                root._startHyprpaper()
            }
        }
    }

    property var activeModule: null
    property var _screenPanels: ({})

    function registerScreenPanels(screenName, panels) {
        if (!screenName || !panels) return
        root._screenPanels[screenName] = panels
    }

    function unregisterScreenPanels(screenName) {
        if (!screenName) return
        delete root._screenPanels[screenName]
    }

    function getFocusedPanels() {
        var monName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        if (monName !== "" && root._screenPanels[monName]) {
            return root._screenPanels[monName]
        }
        for (var key in root._screenPanels) {
            if (root._screenPanels[key]) return root._screenPanels[key]
        }
        return null
    }

    function setActiveModule(mod) {
        if (!mod) {
            clearActiveModule(null)
            return
        }
        if (activeModule === mod) return

        var prev = activeModule
        activeModule = mod

        if (prev) {
            if (typeof prev.collapseModule === "function") {
                prev.collapseModule()
            } else if (prev.expanded !== undefined && prev.expanded) {
                prev.expanded = false
            }
            if (typeof prev.closeMenu === "function") {
                prev.closeMenu()
            }
        }
    }

    function clearActiveModule(mod) {
        if (!mod || activeModule === mod) {
            activeModule = null
        }
    }

    function closeActiveModule() {
        if (activeModule) {
            var prev = activeModule
            activeModule = null
            if (typeof prev.collapseModule === "function") {
                prev.collapseModule()
            } else if (prev.expanded !== undefined && prev.expanded) {
                prev.expanded = false
            }
            if (typeof prev.closeMenu === "function") {
                prev.closeMenu()
            }
        }
    }
    
    property bool lightAvailable: false
    property bool lightActive: true
    property string lightVariant: "light"
    property int lightBrightness: 100
    property int lightHue: 30
    property int lightSaturation: 0
    property int lightColorTemp: 3800
    property bool lightIsColorMode: false
    property string lightDaemonCommand: "light_controller"
    property int targetBrightness: -1
    property int inFlightBrightness: -1
    property int targetColorTemp: -1
    property int inFlightColorTemp: -1
    property int _pendingColorHue: -1
    property int _pendingColorSat: -1

    FileView {
        id: peripheralStateFile
        path: "/tmp/light_state.json"
        blockLoading: false
        watchChanges: true
        onLoaded: root.scheduleLightStateUpdate()
        onFileChanged: peripheralStateFile.reload()
        onTextChanged: root.scheduleLightStateUpdate()
    }

    Timer {
        id: lightStateUpdateTimer
        interval: 75
        repeat: false
        onTriggered: root.updateLightState()
    }

    function scheduleLightStateUpdate() {
        lightStateUpdateTimer.restart()
    }

    function refreshLightStatus() {
        peripheralStateFile.reload()
        root.scheduleLightStateUpdate()
    }

    function updateLightState() {
        var text = peripheralStateFile.text()
        if (!text || text.trim() === "") {
            root.lightAvailable = false
            return
        }

        try {
            var raw = JSON.parse(text)
            var state = (raw && raw.light) ? raw.light : raw
            if (!state) {
                root.lightAvailable = false
                return
            }
            root.lightAvailable = state.status === "connected"

            var brightnessBusy = brightnessCommandTimer.running
                || lightSetBrightnessProc.running
                || (root.targetBrightness >= 0)
                || (root.inFlightBrightness >= 0)

            if (!brightnessBusy) {
                root.lightActive = state.device_on === true
                root.lightVariant = root.lightActive ? "dark" : "neutral"
                if (state.brightness !== undefined) root.lightBrightness = state.brightness
            }

            var colorTempBusy = colorTempCommandTimer.running
                || lightSetTempProc.running
                || lightSetWhiteProc.running
                || (root.targetColorTemp >= 0)
                || (root.inFlightColorTemp >= 0)

            var colorBusy = lightSetColorProc.running
                || (root._pendingColorHue >= 0)
                || lightSetWhiteProc.running
                || colorTempBusy

            if (!colorTempBusy && state.color_temp !== undefined) {
                if (state.color_temp > 0) {
                    root.lightColorTemp = Math.max(2500, Math.min(6500, state.color_temp))
                    root.lightIsColorMode = false
                } else if (!lightSetColorProc.running && root._pendingColorHue < 0) {
                    root.lightIsColorMode = (state.saturation !== undefined && state.saturation > 0)
                }
            }

            if (state.hue !== undefined && !colorBusy) root.lightHue = state.hue
            if (state.saturation !== undefined && !colorBusy) root.lightSaturation = state.saturation
        } catch (error) {
        }
    }

    function toggleLight() {
        if (!root.lightAvailable) return
        if (root.lightActive) {
            root.lightActive = false
            root.lightVariant = "neutral"
            lightOffProc.running = true
        } else {
            root.lightActive = true
            root.lightVariant = "dark"
            lightOnProc.running = true
        }
    }

    Process {
        id: lightOnProc
        command: ["sh", "-c", "light_controller on || ~/.nix-profile/bin/light_controller on"]
        onRunningChanged: if (!running) root.refreshLightStatus()
    }

    Process {
        id: lightOffProc
        command: ["sh", "-c", "light_controller off || ~/.nix-profile/bin/light_controller off"]
        onRunningChanged: if (!running) root.refreshLightStatus()
    }

    function adjustLightBrightness(delta) {
        if (!root.lightAvailable) return

        if (!root.lightActive) {
            root.lightActive = true
            root.lightVariant = "dark"
        }

        var current = (root.targetBrightness >= 0) ? root.targetBrightness : root.lightBrightness
        var next
        if (delta > 0) {
            if (current === 1) {
                next = 5
            } else {
                next = Math.min(100, Math.round((current + delta) / 5) * 5)
            }
        } else {
            next = Math.max(1, Math.min(100, Math.round((current + delta) / 5) * 5))
        }

        root.lightBrightness = next
        root.targetBrightness = next
        brightnessCommandTimer.restart()
    }

    function setLightBrightness(val) {
        if (!root.lightAvailable) return
        if (!root.lightActive) {
            root.lightActive = true
            root.lightVariant = "dark"
        }
        var next = Math.max(1, Math.min(100, val))
        root.lightBrightness = next
        root.targetBrightness = next
        brightnessCommandTimer.restart()
    }

    function startBrightnessCommand() {
        if (lightSetBrightnessProc.running || root.targetBrightness < 0) return
        var target = root.targetBrightness
        root.targetBrightness = -1
        root.inFlightBrightness = target
        lightSetBrightnessProc.targetBrightness = target
        lightSetBrightnessProc.running = true
    }

    Timer {
        id: brightnessCommandTimer
        interval: 180
        repeat: false
        onTriggered: root.startBrightnessCommand()
    }

    Process {
        id: lightSetBrightnessProc
        property int targetBrightness: 100
        command: ["sh", "-c", "light_controller set " + targetBrightness + " || ~/.nix-profile/bin/light_controller set " + targetBrightness]
        onRunningChanged: {
            if (!running) {
                root.inFlightBrightness = -1
                if (root.targetBrightness >= 0 && root.targetBrightness !== targetBrightness) {
                    if (!brightnessCommandTimer.running) {
                        root.startBrightnessCommand()
                    }
                } else {
                    root.refreshLightStatus()
                }
            }
        }
    }

    function setLightColorTemp(kelvin) {
        if (!root.lightAvailable) return
        var next = Math.max(2500, Math.min(6500, Math.round(kelvin)))
        root._pendingColorHue = -1
        root._pendingColorSat = -1
        if (!root.lightActive) {
            root.lightActive = true
            root.lightVariant = "dark"
        }
        root.lightColorTemp = next
        root.lightIsColorMode = false
        root.lightHue = 0
        root.lightSaturation = 0
        root.targetColorTemp = next
        colorTempCommandTimer.restart()
    }

    function startColorTempCommand() {
        if (lightSetTempProc.running || root.targetColorTemp < 0) return
        var target = root.targetColorTemp
        root.targetColorTemp = -1
        root.inFlightColorTemp = target
        lightSetTempProc.targetTemp = target
        lightSetTempProc.running = true
    }

    Timer {
        id: colorTempCommandTimer
        interval: 150
        repeat: false
        onTriggered: root.startColorTempCommand()
    }

    Process {
        id: lightSetTempProc
        property int targetTemp: 3800
        command: ["sh", "-c", "light_controller temp " + targetTemp + " || ~/.nix-profile/bin/light_controller temp " + targetTemp]
        onRunningChanged: {
            if (!running) {
                root.inFlightColorTemp = -1
                if (root.targetColorTemp >= 0 && root.targetColorTemp !== targetTemp) {
                    if (!colorTempCommandTimer.running) {
                        root.startColorTempCommand()
                    }
                } else {
                    root.refreshLightStatus()
                }
            }
        }
    }

    function setLightColor(hue, sat) {
        if (!root.lightAvailable) return
        colorTempCommandTimer.stop()
        root.targetColorTemp = -1
        var h = Math.max(0, Math.min(360, Math.round(hue)))
        var s = Math.max(0, Math.min(100, Math.round(sat)))
        if (!root.lightActive) {
            root.lightActive = true
            root.lightVariant = "dark"
        }
        root.lightHue = h
        root.lightSaturation = s
        root.lightIsColorMode = s > 0
        if (lightSetColorProc.running) {
            root._pendingColorHue = h
            root._pendingColorSat = s
            return
        }
        lightSetColorProc.targetHue = h
        lightSetColorProc.targetSat = s
        lightSetColorProc.running = true
    }

    Process {
        id: lightSetColorProc
        property int targetHue: 30
        property int targetSat: 0
        command: ["sh", "-c", "light_controller color " + targetHue + " " + targetSat + " || ~/.nix-profile/bin/light_controller color " + targetHue + " " + targetSat]
        onRunningChanged: {
            if (!running) {
                if (root._pendingColorHue >= 0) {
                    var nextHue = root._pendingColorHue
                    var nextSat = root._pendingColorSat
                    root._pendingColorHue = -1
                    root._pendingColorSat = -1
                    lightSetColorProc.targetHue = nextHue
                    lightSetColorProc.targetSat = nextSat
                    lightSetColorProc.running = true
                } else {
                    root.refreshLightStatus()
                }
            }
        }
    }

    function setLightWhite() {
        if (!root.lightAvailable) return
        colorTempCommandTimer.stop()
        root.targetColorTemp = -1
        root._pendingColorHue = -1
        root._pendingColorSat = -1
        root.lightActive = true
        root.lightVariant = "dark"
        root.lightColorTemp = 3800
        root.lightIsColorMode = false
        root.lightHue = 0
        root.lightSaturation = 0
        lightSetWhiteProc.running = true
    }

    Process {
        id: lightSetWhiteProc
        command: ["sh", "-c", "light_controller white || ~/.nix-profile/bin/light_controller white"]
        onRunningChanged: if (!running) root.refreshLightStatus()
    }

    property bool muted: false
    property double notifVolume: 0.2

    property bool nightLightActive: false

    function toggleNightLight() {
        root.nightLightActive = !root.nightLightActive
        if (root.nightLightActive) {
            startNightLightProc.running = true
        } else {
            killNightLightProc.running = true
        }
    }

    Process {
        id: startNightLightProc
        command: ["bash", "-c", "wlsunset -l 47.5 -L 19.0 -t 3500 -T 5000"]
    }

    Process {
        id: killNightLightProc
        command: ["bash", "-c", "pkill wlsunset"]
    }

    readonly property string pingSoundPath: Quickshell.env("HOME") + "/nixos-config/misc/ping.ogg"
    property double _lastSoundAt: 0

    function playNotificationSound(notification) {
        if (!root.muted && root.notifVolume > 0) {
            if (notification && notification.hints) {
                var suppress = notification.hints["suppress-sound"]
                if (suppress === true || suppress === 1 || suppress === "true") return
            }
            var now = Date.now()
            if (now - root._lastSoundAt < 150) return
            root._lastSoundAt = now
            Quickshell.execDetached(["pw-play", "--volume", String(root.notifVolume / 2), root.pingSoundPath])
        }
    }

    // Notifications ordered newest first in JS structures for O(1) lookup and O(N) grouping.
    property var _notifications: []
    property var _notifByKey: ({})
    property var _notifMeta: ({})
    property var _groupsByApp: ({})
    property int totalNotificationCount: 0
    property int dismissingCount: 0

    ListModel { id: appGroupsModel }
    property alias groupsModel: appGroupsModel

    signal notificationListChanged()
    signal notificationAddedAtTop()

    function groupKey(n) { return (n && n.appName) ? n.appName : "Unknown" }
    function notifKey(n) { return (n && n.id !== undefined && n.id !== null) ? "" + n.id : "" + n }
    function _valueKey(v) { return typeof v === "string" ? v : root.notifKey(v) }
    function notificationsOf(appName) { return root._groupsByApp[appName] || [] }
    function getNotificationMeta(n) { return n ? (root._notifMeta[root.notifKey(n)] || null) : null }
    function getAddedAt(n) { var m = root.getNotificationMeta(n); return m ? m.addedAt : 0 }

    readonly property var _shortDays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var _shortMonths: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    function formatNotificationTimestamp(addedAt, nowMs) {
        var now = (nowMs !== undefined && nowMs > 0) ? nowMs : Date.now()
        var ts = (addedAt !== undefined && addedAt > 0) ? addedAt : now
        var d = new Date(ts)
        var timeStr = Qt.formatDateTime(d, "HH:mm")
        var ageMs = now - ts
        var dayMs = 86400000
        if (ageMs < dayMs) return timeStr
        var nowDate = new Date(now)
        if (ageMs < 7 * dayMs && d.getDay() !== nowDate.getDay()) {
            return root._shortDays[d.getDay()] + " " + timeStr
        }
        return root._shortMonths[d.getMonth()] + " " + d.getDate() + " " + timeStr
    }

    // Reconcile ListModel using remove/move/insert only so delegates keep animations.
    function syncModel(model, role, values) {
        var keep = {}
        for (var k = 0; k < values.length; ++k) keep[root._valueKey(values[k])] = true
        for (var r = model.count - 1; r >= 0; --r) {
            if (!keep[root._valueKey(model.get(r)[role])]) model.remove(r)
        }
        for (var t = 0; t < values.length; ++t) {
            var wk = root._valueKey(values[t])
            if (t < model.count && root._valueKey(model.get(t)[role]) === wk) continue
            var found = -1
            for (var j = t + 1; j < model.count; ++j) {
                if (root._valueKey(model.get(j)[role]) === wk) { found = j; break }
            }
            if (found >= 0) {
                model.move(found, t, 1)
            } else {
                var row = {}
                row[role] = values[t]
                model.insert(t, row)
            }
        }
    }

    function syncGroups() {
        var groups = {}
        var names = []
        var list = root._notifications
        for (var i = 0; i < list.length; ++i) {
            var d = list[i]
            if (!d) continue
            var k = root.groupKey(d)
            if (!groups[k]) {
                groups[k] = []
                names.push(k)
            }
            groups[k].push(d)
        }
        root._groupsByApp = groups
        root.syncModel(appGroupsModel, "appName", names)
        root.notificationListChanged()
    }

    // Groups default to expanded; map stores collapsed keys only.
    property var collapsedGroups: ({})

    function isGroupExpanded(appName) {
        return root.collapsedGroups[appName] !== true
    }

    function setGroupExpanded(appName, expanded) {
        var copy = Object.assign({}, root.collapsedGroups)
        if (expanded) delete copy[appName]
        else copy[appName] = true
        root.collapsedGroups = copy
    }

    function toggleGroupExpanded(appName) {
        root.setGroupExpanded(appName, !root.isGroupExpanded(appName))
    }

    // Key -> { startAt, expireAt, duration, rev }; expireAt=0 && duration=0 means persistent.
    property var activeToasts: ({})
    property int _toastRevCounter: 0
    readonly property bool hasActiveToasts: Object.keys(root.activeToasts).length > 0

    function getToastTimeout(n) {
        if (!n || n.urgency === Notif.NotificationUrgency.Critical) return 0
        // Quickshell passes expire_timeout as ms; treat values < 100 as seconds.
        if (n.expireTimeout > 0) {
            return Math.round(n.expireTimeout < 100 ? n.expireTimeout * 1000 : n.expireTimeout)
        }
        return 5000
    }

    function getActiveToast(n) {
        if (!n) return null
        var entry = root.activeToasts[root.notifKey(n)]
        return entry !== undefined ? entry : null
    }

    function isToastActive(n) {
        return root.getActiveToast(n) !== null
    }

    function scheduleNextToastExpiry() {
        var minExpire = 0
        for (var k in root.activeToasts) {
            var entry = root.activeToasts[k]
            if (entry && entry.expireAt > 0 && (minExpire === 0 || entry.expireAt < minExpire)) {
                minExpire = entry.expireAt
            }
        }
        if (minExpire > 0) {
            toastTicker.interval = Math.max(1, minExpire - Date.now())
            toastTicker.restart()
        } else {
            toastTicker.stop()
        }
    }

    function markToastActive(n) {
        if (!n) return
        var timeout = root.getToastTimeout(n)
        var now = Date.now()
        var copy = Object.assign({}, root.activeToasts)
        root._toastRevCounter += 1
        copy[root.notifKey(n)] = {
            startAt: now,
            expireAt: timeout > 0 ? now + timeout : 0,
            duration: timeout > 0 ? timeout : 0,
            rev: root._toastRevCounter
        }
        root.activeToasts = copy
        root.scheduleNextToastExpiry()
    }

    function dismissActiveToast(n) {
        var k = root.notifKey(n)
        if (root.activeToasts[k] === undefined) return
        var copy = Object.assign({}, root.activeToasts)
        delete copy[k]
        root.activeToasts = copy
        root.scheduleNextToastExpiry()
    }

    Timer {
        id: toastTicker
        interval: 50
        repeat: false
        onTriggered: {
            var now = Date.now()
            var copy = {}
            var changed = false
            for (var k in root.activeToasts) {
                var entry = root.activeToasts[k]
                if (entry && entry.expireAt > 0 && now >= entry.expireAt) {
                    changed = true
                } else {
                    copy[k] = entry
                }
            }
            if (changed) root.activeToasts = copy
            root.scheduleNextToastExpiry()
        }
    }

    // Key -> removal timestamp in ms.
    property var dismissingNotifs: ({})

    function isNotificationDismissing(n) {
        return !!n && root.dismissingNotifs[root.notifKey(n)] !== undefined
    }

    function scheduleNextDismiss() {
        var minRemove = 0
        for (var k in root.dismissingNotifs) {
            var removeAt = root.dismissingNotifs[k]
            if (removeAt > 0 && (minRemove === 0 || removeAt < minRemove)) {
                minRemove = removeAt
            }
        }
        if (minRemove > 0) {
            dismissTicker.interval = Math.max(1, minRemove - Date.now())
            dismissTicker.restart()
        } else {
            dismissTicker.stop()
        }
    }

    Timer {
        id: dismissTicker
        interval: 25
        repeat: false
        onTriggered: {
            var now = Date.now()
            var remaining = {}
            var remainingCount = 0
            var toRemoveSet = {}
            var hasRemovals = false
            for (var k in root.dismissingNotifs) {
                var removeAt = root.dismissingNotifs[k]
                if (now >= removeAt) {
                    toRemoveSet[k] = true
                    hasRemovals = true
                } else {
                    remaining[k] = removeAt
                    remainingCount += 1
                }
            }
            if (hasRemovals) {
                var kept = []
                var dismissedObjs = []
                var list = root._notifications
                for (var i = 0; i < list.length; ++i) {
                    var d = list[i]
                    var dk = root.notifKey(d)
                    if (d && toRemoveSet[dk]) {
                        delete root._notifByKey[dk]
                        delete root._notifMeta[dk]
                        dismissedObjs.push(d)
                    } else if (d) {
                        kept.push(d)
                    }
                }
                root._notifications = kept
                root.totalNotificationCount = kept.length
                root.dismissingNotifs = remaining
                root.dismissingCount = remainingCount
                root.syncGroups()

                // Invoke dismiss after cleanup so closed callbacks exit in O(1).
                for (var j = 0; j < dismissedObjs.length; ++j) {
                    if (dismissedObjs[j].dismiss) dismissedObjs[j].dismiss()
                }
            }
            root.scheduleNextDismiss()
        }
    }

    function addNotification(n) {
        if (!n) return
        var k = root.notifKey(n)
        var now = Date.now()
        var prev = root._notifMeta[k]
        root._notifMeta[k] = {
            addedAt: now,
            cachedImage: (n.image && n.image !== "") ? n.image : (prev ? prev.cachedImage : "")
        }
        if (root.dismissingNotifs[k] !== undefined) {
            var copy = Object.assign({}, root.dismissingNotifs)
            delete copy[k]
            root.dismissingNotifs = copy
            root.dismissingCount = Math.max(0, root.dismissingCount - 1)
            root.scheduleNextDismiss()
        }
        if (root._notifByKey[k] === undefined) {
            root._notifByKey[k] = n
            root._notifications.unshift(n)
            root.totalNotificationCount = root._notifications.length
            root.notificationAddedAtTop()
        } else {
            var i = root._notifications.indexOf(n)
            if (i < 0) {
                for (var j = 0; j < root._notifications.length; ++j) {
                    if (root.notifKey(root._notifications[j]) === k) { i = j; root._notifications[j] = n; root._notifByKey[k] = n; break }
                }
            }
            if (i > 0) {
                root._notifications.splice(i, 1)
                root._notifications.unshift(n)
                root.notificationAddedAtTop()
            }
        }
        root.syncGroups()
    }

    function removeNotification(n) {
        if (!n) return
        var k = root.notifKey(n)
        if (root._notifByKey[k] === undefined) {
            if (root.activeToasts[k] !== undefined) root.dismissActiveToast(n)
            if (root.dismissingNotifs[k] !== undefined) {
                var dc = Object.assign({}, root.dismissingNotifs)
                delete dc[k]
                root.dismissingNotifs = dc
                root.dismissingCount = Math.max(0, root.dismissingCount - 1)
                root.scheduleNextDismiss()
            }
            return
        }
        if (root.activeToasts[k] !== undefined) root.dismissActiveToast(n)
        if (root.dismissingNotifs[k] !== undefined) {
            var copy = Object.assign({}, root.dismissingNotifs)
            delete copy[k]
            root.dismissingNotifs = copy
            root.dismissingCount = Math.max(0, root.dismissingCount - 1)
            root.scheduleNextDismiss()
        }
        delete root._notifByKey[k]
        delete root._notifMeta[k]
        for (var i = 0; i < root._notifications.length; ++i) {
            if (root.notifKey(root._notifications[i]) === k) {
                root._notifications.splice(i, 1)
                break
            }
        }
        root.totalNotificationCount = root._notifications.length
        root.syncGroups()
    }

    function dismissNotification(n) {
        if (!n) return
        var k = root.notifKey(n)
        if (root.dismissingNotifs[k] !== undefined) return
        root.dismissActiveToast(n)
        var copy = Object.assign({}, root.dismissingNotifs)
        copy[k] = Date.now() + Theme.verticalDuration
        root.dismissingNotifs = copy
        root.dismissingCount += 1
        root.scheduleNextDismiss()
    }

    function dismissGroup(appName) {
        var list = root.notificationsOf(appName)
        if (list.length === 0) return
        var toastCopy = null
        var dismissCopy = null
        var added = 0
        var exp = Date.now() + Theme.verticalDuration
        for (var i = 0; i < list.length; ++i) {
            var n = list[i]
            var k = root.notifKey(n)
            if (root.activeToasts[k] !== undefined) {
                if (!toastCopy) toastCopy = Object.assign({}, root.activeToasts)
                delete toastCopy[k]
            }
            if (root.dismissingNotifs[k] === undefined) {
                if (!dismissCopy) dismissCopy = Object.assign({}, root.dismissingNotifs)
                dismissCopy[k] = exp
                added += 1
            }
        }
        if (toastCopy) {
            root.activeToasts = toastCopy
            root.scheduleNextToastExpiry()
        }
        if (dismissCopy) {
            root.dismissingNotifs = dismissCopy
            root.dismissingCount += added
            root.scheduleNextDismiss()
        }
    }

    Connections {
        target: server.trackedNotifications
        function onObjectRemovedPost(object, index) {
            root.removeNotification(object)
        }
    }

    Notif.NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        inlineReplySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: notification => {
            var alreadyTracked = root._notifByKey[root.notifKey(notification)] !== undefined
            notification.tracked = true
            root.addNotification(notification)
            root.markToastActive(notification)
            root.playNotificationSound(notification)

            if (!alreadyTracked) {
                notification.closed.connect(() => {
                    root.removeNotification(notification)
                })

                var onUpdated = function() {
                    root.addNotification(notification)
                    root.markToastActive(notification)
                    root.playNotificationSound(notification)
                }
                notification.bodyChanged.connect(onUpdated)
                notification.summaryChanged.connect(onUpdated)
                notification.imageChanged.connect(onUpdated)

                var onTimerMetaChanged = function() {
                    if (root.isToastActive(notification)) {
                        root.markToastActive(notification)
                    }
                }
                notification.expireTimeoutChanged.connect(onTimerMetaChanged)
                notification.urgencyChanged.connect(onTimerMetaChanged)
            }
        }
    }

    property real weatherTemperature: 0
    property string weatherIcon: "󰖐"
    property string weatherDesc: "…"
    property bool weatherIsDay: true
    property bool weatherLoaded: false
    property bool weatherUpdating: false
    property double weatherLastUpdated: 0
    property string weatherTimeAgo: ""
    property var weatherHourlyForecast: []
    property var weatherDailyForecast: []

    readonly property string weatherApiUrl:
        "https://api.open-meteo.com/v1/forecast" +
        "?latitude=47.5049&longitude=19.0495" +
        "&current=temperature_2m,weather_code,is_day" +
        "&hourly=temperature_2m,weather_code,is_day" +
        "&daily=weather_code,temperature_2m_max,temperature_2m_min" +
        "&forecast_days=10" +
        "&past_days=2" +
        "&timezone=Europe%2FBudapest"

    function fetchWeather() {
        if (root.weatherUpdating) return
        root.weatherUpdating = true
        weatherFetchProc.running = false
        weatherFetchProc.running = true
    }

    function parseWeatherJson() {
        var text = weatherJsonFile.text()
        if (!text || text.trim() === "") return
        try {
            var data = JSON.parse(text)
            if (!data || data.error || !data.current) {
                if (data && data.reason) {
                    console.warn("SharedState (Weather): API response contains error:", data.reason)
                }
                return
            }
            var cur = data.current
            if (cur.temperature_2m !== undefined) {
                root.weatherTemperature = Math.round(cur.temperature_2m)
            }
            root.weatherIsDay       = cur.is_day === 1
            var wmo = cur.weather_code !== undefined ? cur.weather_code : 0
            root.weatherIcon = root.wmoIcon(wmo, root.weatherIsDay)
            root.weatherDesc = root.wmoDesc(wmo)

            var h = data.hourly
            if (h && h.time && h.temperature_2m && h.weather_code && h.is_day) {
                var hData = []
                var nowTime = new Date().getTime()
                var startIndex = 0
                for (var i = 0; i < h.time.length; i++) {
                    var tzTime = new Date(h.time[i]) 
                    if (tzTime.getTime() > nowTime) {
                        startIndex = i
                        break
                    }
                }
                for (var j = 0; j < 25; j++) {
                    var idx = startIndex + j
                    if (idx < h.time.length && h.temperature_2m[idx] !== undefined) {
                        var t = new Date(h.time[idx])
                        var hrs = t.getHours().toString().padStart(2, '0')
                        var mins = t.getMinutes().toString().padStart(2, '0')
                        hData.push({
                            time: hrs + ":" + mins,
                            temp: Math.round(h.temperature_2m[idx]),
                            icon: root.wmoIcon(h.weather_code[idx], h.is_day[idx] === 1)
                        })
                    }
                }
                root.weatherHourlyForecast = hData
            }

            var d = data.daily
            if (d && d.time && d.temperature_2m_max && d.temperature_2m_min && d.weather_code) {
                var dData = []
                var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
                for (var k = 0; k < d.time.length; k++) {
                    var date = new Date(d.time[k])
                    var dayName = (k === 2) ? "Today" : days[date.getDay()]
                    var dateStr = date.getDate() + " " + months[date.getMonth()]
                    dData.push({
                        day: dayName,
                        date: dateStr,
                        icon: root.wmoIcon(d.weather_code[k], true),
                        maxTemp: Math.round(d.temperature_2m_max[k]),
                        minTemp: Math.round(d.temperature_2m_min[k])
                    })
                }
                root.weatherDailyForecast = dData
            }
            root.weatherLoaded = true
        } catch (e) {
            console.warn("SharedState (Weather): JSON parse error", e)
        }
    }

    // Updates relative time every 30s and refreshes weather every 10m.
    Timer {
        id: weatherTimer
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            root.updateWeatherTimeAgo()
            if (Date.now() - root.weatherLastUpdated >= 600000) {
                root.fetchWeather()
            }
        }
    }

    function updateWeatherTimeAgo() {
        if (!root.weatherLastUpdated || root.weatherLastUpdated <= 0) {
            root.weatherTimeAgo = ""
            return
        }
        var diffSec = Math.floor((Date.now() - root.weatherLastUpdated) / 1000)
        if (diffSec < 0) diffSec = 0
        if (diffSec < 45) {
            root.weatherTimeAgo = "just now"
        } else if (diffSec < 3600) {
            root.weatherTimeAgo = Math.floor(diffSec / 60) + "m ago"
        } else if (diffSec < 86400) {
            var h = Math.floor(diffSec / 3600)
            var m = Math.floor((diffSec % 3600) / 60)
            root.weatherTimeAgo = h + "h" + (m > 0 ? " " + m + "m" : "") + " ago"
        } else {
            root.weatherTimeAgo = Math.floor(diffSec / 86400) + "d ago"
        }
    }

    Process {
        id: weatherFetchProc
        command: [
            "sh", "-c",
            "curl -sf --max-time 15 '" + root.weatherApiUrl + "' -o /tmp/weather.json.tmp && " +
            "grep -q '\"current\"' /tmp/weather.json.tmp && " +
            "mv /tmp/weather.json.tmp /tmp/weather.json && " +
            "date +%s > /tmp/weather_updated_at.txt || rm -f /tmp/weather.json.tmp"
        ]
        onRunningChanged: {
            if (!running) {
                root.weatherUpdating = false
                weatherJsonFile.reload()
                weatherUpdatedFile.reload()
                root.readWeatherLastUpdated()
                root.parseWeatherJson()
                root.updateWeatherTimeAgo()
            }
        }
    }

    FileView {
        id: weatherUpdatedFile
        path: "/tmp/weather_updated_at.txt"
        blockLoading: false
        watchChanges: true
        onLoaded: root.readWeatherLastUpdated()
        onFileChanged: root.readWeatherLastUpdated()
        onTextChanged: root.readWeatherLastUpdated()
    }

    function readWeatherLastUpdated() {
        var txt = weatherUpdatedFile.text()
        if (txt && txt.trim() !== "") {
            var val = parseInt(txt.trim(), 10)
            if (!isNaN(val) && val > 0) {
                root.weatherLastUpdated = val * 1000
                root.updateWeatherTimeAgo()
                return
            }
        }
    }

    FileView {
        id: weatherJsonFile
        path: "/tmp/weather.json"
        blockLoading: false
        watchChanges: true
        onLoaded: root.parseWeatherJson()
        onFileChanged: root.parseWeatherJson()
        onTextChanged: root.parseWeatherJson()
    }

    function wmoIcon(code, day) {
        if (code === 0)                  return day ? "󰖙" : "󰖔"  // clear sky
        if (code === 1)                  return day ? "󰖙" : "󰖔"  // mainly clear
        if (code === 2)                  return day ? "󰖕" : "󰼱"  // partly cloudy
        if (code === 3)                  return "󰖐"               // overcast
        if (code === 45 || code === 48)  return "󰖑"               // fog / rime fog
        if (code >= 51 && code <= 55)    return "󰖗"               // drizzle
        if (code >= 56 && code <= 57)    return "󰙿"               // freezing drizzle
        if (code >= 61 && code <= 65)    return "󰖗"               // rain
        if (code >= 66 && code <= 67)    return "󰙿"               // freezing rain
        if (code >= 71 && code <= 75)    return "󰼶"               // snow
        if (code === 77)                 return "󰼶"               // snow grains
        if (code >= 80 && code <= 82)    return "󰖗"               // rain showers
        if (code >= 85 && code <= 86)    return "󰼶"               // snow showers
        if (code === 95)                 return "󰖓"               // thunderstorm
        if (code >= 96 && code <= 99)    return "󰖓"               // thunderstorm + hail
        return "󰖐"
    }

    function wmoDesc(code) {
        if (code === 0)                  return "Clear"
        if (code === 1)                  return "Mostly clear"
        if (code === 2)                  return "Partly cloudy"
        if (code === 3)                  return "Overcast"
        if (code === 45 || code === 48)  return "Foggy"
        if (code >= 51 && code <= 55)    return "Drizzle"
        if (code >= 56 && code <= 57)    return "Freezing drizzle"
        if (code >= 61 && code <= 65)    return "Rain"
        if (code >= 66 && code <= 67)    return "Freezing rain"
        if (code >= 71 && code <= 75)    return "Snow"
        if (code === 77)                 return "Snow grains"
        if (code >= 80 && code <= 82)    return "Showers"
        if (code >= 85 && code <= 86)    return "Snow showers"
        if (code === 95)                 return "Thunderstorm"
        if (code >= 96 && code <= 99)    return "Thunderstorm"
        return "Unknown"
    }

    property var calendarEventsByDate: ({})
    property var calendarEventColorsByDate: ({})
    property var calendars: []
    property var calendarUpcomingEvents: []
    property bool hasCalendarUrl: false
    property bool calendarUpdating: false

    function fetchCalendar() {
        if (root.calendarUpdating) return
        root.calendarUpdating = true
        fetchCalendarProc.running = false
        fetchCalendarProc.running = true
    }

    function reloadCalendarEventsFromJson() {
        var text = calendarJsonFile.text()
        if (!text || text.trim() === "") return
        try {
            var data = JSON.parse(text)
            root.calendarEventsByDate = data.events_by_date || {}
            root.calendarEventColorsByDate = data.event_colors_by_date || {}
            root.calendars = data.calendars || []
            root.calendarUpcomingEvents = data.upcoming || []
            root.hasCalendarUrl = (data.has_url === true)
        } catch (e) {
            console.log("SharedState: Error parsing calendar json:", e)
        }
    }

    Timer {
        id: calendarRefreshTimer
        interval: 900000
        running: true
        repeat: true
        onTriggered: root.fetchCalendar()
    }

    Process {
        id: fetchCalendarProc
        command: ["node", Quickshell.env("HOME") + "/.config/quickshell/scripts/fetch_calendar.js"]
        onRunningChanged: {
            if (!running) {
                root.calendarUpdating = false
                calendarJsonFile.reload()
                root.reloadCalendarEventsFromJson()
            }
        }
    }

    FileView {
        id: calendarJsonFile
        path: "/tmp/quickshell_calendar.json"
        blockLoading: false
        watchChanges: true
        onLoaded: root.reloadCalendarEventsFromJson()
        onFileChanged: root.reloadCalendarEventsFromJson()
        onTextChanged: root.reloadCalendarEventsFromJson()
    }

    Component.onCompleted: {
        root.readWeatherLastUpdated()
        root.parseWeatherJson()
        root.fetchWeather()
        root.reloadCalendarEventsFromJson()
        root.fetchCalendar()
    }
}