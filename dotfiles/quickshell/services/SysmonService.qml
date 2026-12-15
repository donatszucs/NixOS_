pragma Singleton
import QtQuick
import Quickshell.Io

import "../elements"

Item {
    id: root

    property int activeViewers: 0
    property bool _discovered: false

    property string cpuTempPath: ""
    property string cpuPowerKind: ""
    property string cpuPowerPath: ""
    property real cpuRaplMaxUj: 0
    property string gpuBackend: ""
    property string amdBusyPath: ""
    property string amdVramUsedPath: ""
    property string amdVramTotalPath: ""
    property string amdTempPath: ""
    property string amdPowerPath: ""

    property string cpuUsage: "0.0%"
    property real cpuPercent: 0
    property real cpuTempC: 0
    property string cpuTempText: ""
    property bool hasCpuTemp: false

    property string ramUsage: "0.0 / 0.0 GB"
    property real ramPercent: 0

    property string gpuUsage: "0%"
    property real gpuPercent: 0
    property real gpuTempC: 0
    property string gpuTempText: ""
    property bool hasGpuTemp: false

    property string vramUsage: "0.0 / 0.0 GB"
    property real vramPercent: 0

    property real cpuPowerW: 0
    property bool hasCpuPower: false
    property real gpuPowerW: 0
    property real gpuPowerLimitW: 0
    property bool hasGpuPower: false

    property real _prevCpuTotal: -1
    property real _prevCpuActive: -1
    property real _prevRaplUj: -1
    property real _prevRaplMs: -1
    property real _amdVramUsedMb: 0
    property real _amdVramTotalMb: 0

    readonly property string powerLabel: (hasCpuPower && hasGpuPower)
        ? "PWR"
        : (hasGpuPower ? "GPU PWR" : (hasCpuPower ? "CPU PWR" : "PWR"))

    readonly property string powerSubtext: (hasCpuPower && hasGpuPower)
        ? ("C:" + Math.round(cpuPowerW) + " G:" + Math.round(gpuPowerW))
        : ""

    readonly property string powerValue: {
        if (hasCpuPower && hasGpuPower) {
            return Math.round(cpuPowerW + gpuPowerW) + " W"
        }
        if (hasGpuPower) {
            if (gpuPowerLimitW > 0) {
                return Math.round(gpuPowerW) + " / " + Math.round(gpuPowerLimitW) + " W"
            }
            return Math.round(gpuPowerW) + " W"
        }
        if (hasCpuPower) {
            return Math.round(cpuPowerW) + " W"
        }
        return "-- W"
    }

    readonly property real powerPercent: {
        if (hasGpuPower && gpuPowerLimitW > 0) {
            var refW = hasCpuPower ? (cpuPowerW + gpuPowerW) : gpuPowerW
            var refMax = hasCpuPower ? (gpuPowerLimitW + 65) : gpuPowerLimitW
            return Math.max(0, Math.min(100, (refW / refMax) * 100))
        }
        if (hasCpuPower) {
            return Math.max(0, Math.min(100, (cpuPowerW / 65) * 100))
        }
        return 0
    }

    function loadColor(pct, baseColor) {
        if (pct >= 90) return Theme.statusRed
        if (pct >= 75) return Theme.statusYellow
        return baseColor
    }

    function tempColor(tempC, baseColor) {
        if (tempC >= 85) return Theme.statusRed
        if (tempC >= 72) return Theme.statusYellow
        return baseColor
    }

    function sampleSysfs() {
        procStatView.reload()
        procMemView.reload()
        if (cpuTempPath !== "") cpuTempView.reload()
        if (cpuPowerPath !== "") cpuPowerView.reload()
        if (gpuBackend === "amd") {
            if (amdBusyPath !== "") amdBusyView.reload()
            if (amdVramUsedPath !== "") amdVramUsedView.reload()
            if (amdVramTotalPath !== "") amdVramTotalView.reload()
            if (amdTempPath !== "") amdTempView.reload()
            if (amdPowerPath !== "") amdPowerView.reload()
        }
    }

    function registerViewer() {
        activeViewers++
        if (activeViewers === 1) {
            _prevCpuTotal = -1
            _prevCpuActive = -1
            _prevRaplUj = -1
            _prevRaplMs = -1
            if (!_discovered) {
                _discovered = true
                sensorDiscoveryProc.running = true
            }
            if (!SharedState.vramSavingMode) {
                sampleSysfs()
                warmupTimer.restart()
            }
        }
    }

    function unregisterViewer() {
        activeViewers = Math.max(0, activeViewers - 1)
        if (activeViewers === 0) {
            warmupTimer.stop()
            _prevCpuTotal = -1
            _prevCpuActive = -1
            _prevRaplUj = -1
            _prevRaplMs = -1
        }
    }

    // Take a fast second sample so delta metrics populate without waiting 1s.
    Timer {
        id: warmupTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (root.activeViewers > 0 && !SharedState.vramSavingMode) {
                root.sampleSysfs()
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 1000
        running: root.activeViewers > 0 && !SharedState.vramSavingMode
        repeat: true
        onTriggered: root.sampleSysfs()
    }

    Process {
        id: sensorDiscoveryProc
        command: [
            "bash", "-c",
            "CPU_TEMP=\"\"\n" +
            "for d in /sys/class/hwmon/hwmon*; do\n" +
            "  [ -r \"$d/name\" ] || continue\n" +
            "  n=$(cat \"$d/name\" 2>/dev/null)\n" +
            "  case \"$n\" in\n" +
            "    k10temp|zenpower|zenergy)\n" +
            "      for lbl in Tdie Tctl Tccd1; do\n" +
            "        for lf in \"$d\"/temp*_label; do\n" +
            "          [ -r \"$lf\" ] || continue\n" +
            "          if [ \"$(cat \"$lf\" 2>/dev/null)\" = \"$lbl\" ]; then\n" +
            "            cand=\"${lf%_label}_input\"\n" +
            "            if [ -r \"$cand\" ]; then CPU_TEMP=\"$cand\"; break 3; fi\n" +
            "          fi\n" +
            "        done\n" +
            "      done\n" +
            "      if [ -z \"$CPU_TEMP\" ] && [ -r \"$d/temp1_input\" ]; then CPU_TEMP=\"$d/temp1_input\"; break; fi\n" +
            "      ;;\n" +
            "    coretemp)\n" +
            "      for lf in \"$d\"/temp*_label; do\n" +
            "        [ -r \"$lf\" ] || continue\n" +
            "        if [ \"$(cat \"$lf\" 2>/dev/null)\" = \"Package id 0\" ]; then\n" +
            "          cand=\"${lf%_label}_input\"\n" +
            "          if [ -r \"$cand\" ]; then CPU_TEMP=\"$cand\"; break 2; fi\n" +
            "        fi\n" +
            "      done\n" +
            "      if [ -z \"$CPU_TEMP\" ] && [ -r \"$d/temp1_input\" ]; then CPU_TEMP=\"$d/temp1_input\"; break; fi\n" +
            "      ;;\n" +
            "  esac\n" +
            "done\n" +
            "if [ -z \"$CPU_TEMP\" ]; then\n" +
            "  for d in /sys/class/hwmon/hwmon*; do\n" +
            "    [ -r \"$d/name\" ] || continue\n" +
            "    n=$(cat \"$d/name\" 2>/dev/null)\n" +
            "    case \"$n\" in\n" +
            "      cpu_thermal|acpitz)\n" +
            "        if [ -r \"$d/temp1_input\" ]; then CPU_TEMP=\"$d/temp1_input\"; break; fi\n" +
            "        ;;\n" +
            "    esac\n" +
            "  done\n" +
            "fi\n" +
            "CPU_PWR_KIND=\"\"; CPU_PWR_PATH=\"\"; CPU_RAPL_MAX=0\n" +
            "if cat /sys/class/powercap/intel-rapl:0/energy_uj >/dev/null 2>&1; then\n" +
            "  CPU_PWR_KIND=\"rapl\"\n" +
            "  CPU_PWR_PATH=\"/sys/class/powercap/intel-rapl:0/energy_uj\"\n" +
            "  CPU_RAPL_MAX=$(cat /sys/class/powercap/intel-rapl:0/max_energy_range_uj 2>/dev/null || echo 0)\n" +
            "else\n" +
            "  for d in /sys/class/hwmon/hwmon*; do\n" +
            "    [ -r \"$d/name\" ] || continue\n" +
            "    n=$(cat \"$d/name\" 2>/dev/null)\n" +
            "    case \"$n\" in\n" +
            "      zenpower|zenergy|amd_energy|fam15h_power|k10temp|coretemp)\n" +
            "        for pf in \"$d/power1_average\" \"$d/power1_input\"; do\n" +
            "          if cat \"$pf\" >/dev/null 2>&1; then\n" +
            "            CPU_PWR_KIND=\"hwmon\"\n" +
            "            CPU_PWR_PATH=\"$pf\"\n" +
            "            break 2\n" +
            "          fi\n" +
            "        done\n" +
            "        ;;\n" +
            "    esac\n" +
            "  done\n" +
            "fi\n" +
            "GPU_BACKEND=\"\"; AMD_BUSY=\"\"; AMD_VRAM_USED=\"\"; AMD_VRAM_TOTAL=\"\"; AMD_TEMP=\"\"; AMD_PWR=\"\"\n" +
            "if nvidia-smi -i 0 --query-gpu=name --format=csv,noheader >/dev/null 2>&1; then\n" +
            "  GPU_BACKEND=\"nvidia\"\n" +
            "else\n" +
            "  for dev in /sys/class/drm/card*/device; do\n" +
            "    [ -r \"$dev/gpu_busy_percent\" ] || continue\n" +
            "    GPU_BACKEND=\"amd\"\n" +
            "    AMD_BUSY=\"$dev/gpu_busy_percent\"\n" +
            "    [ -r \"$dev/mem_info_vram_used\" ] && AMD_VRAM_USED=\"$dev/mem_info_vram_used\"\n" +
            "    [ -r \"$dev/mem_info_vram_total\" ] && AMD_VRAM_TOTAL=\"$dev/mem_info_vram_total\"\n" +
            "    for hd in \"$dev\"/hwmon/hwmon*; do\n" +
            "      [ -r \"$hd/temp1_input\" ] && AMD_TEMP=\"$hd/temp1_input\"\n" +
            "      if [ -r \"$hd/power1_average\" ]; then AMD_PWR=\"$hd/power1_average\"\n" +
            "      elif [ -r \"$hd/power1_input\" ]; then AMD_PWR=\"$hd/power1_input\"; fi\n" +
            "      break\n" +
            "    done\n" +
            "    break\n" +
            "  done\n" +
            "fi\n" +
            "printf \"CPU_TEMP=%s\\nCPU_PWR_KIND=%s\\nCPU_PWR_PATH=%s\\nCPU_RAPL_MAX=%s\\nGPU_BACKEND=%s\\nAMD_BUSY=%s\\nAMD_VRAM_USED=%s\\nAMD_VRAM_TOTAL=%s\\nAMD_TEMP=%s\\nAMD_PWR=%s\\n\" " +
            "\"$CPU_TEMP\" \"$CPU_PWR_KIND\" \"$CPU_PWR_PATH\" \"$CPU_RAPL_MAX\" \"$GPU_BACKEND\" " +
            "\"$AMD_BUSY\" \"$AMD_VRAM_USED\" \"$AMD_VRAM_TOTAL\" \"$AMD_TEMP\" \"$AMD_PWR\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i]
                    var eq = line.indexOf("=")
                    if (eq === -1) continue
                    var key = line.substring(0, eq).trim()
                    var val = line.substring(eq + 1).trim()
                    if (key === "CPU_TEMP") root.cpuTempPath = val
                    else if (key === "CPU_PWR_KIND") root.cpuPowerKind = val
                    else if (key === "CPU_PWR_PATH") root.cpuPowerPath = val
                    else if (key === "CPU_RAPL_MAX") {
                        var maxVal = parseFloat(val)
                        root.cpuRaplMaxUj = isNaN(maxVal) ? 0 : maxVal
                    }
                    else if (key === "GPU_BACKEND") root.gpuBackend = val
                    else if (key === "AMD_BUSY") root.amdBusyPath = val
                    else if (key === "AMD_VRAM_USED") root.amdVramUsedPath = val
                    else if (key === "AMD_VRAM_TOTAL") root.amdVramTotalPath = val
                    else if (key === "AMD_TEMP") root.amdTempPath = val
                    else if (key === "AMD_PWR") root.amdPowerPath = val
                }
                if (root.activeViewers > 0 && !SharedState.vramSavingMode) {
                    root.sampleSysfs()
                }
            }
        }
    }

    FileView {
        id: procStatView
        path: "/proc/stat"
        printErrors: false
        watchChanges: false
        onLoaded: {
            var txt = procStatView.text()
            if (!txt) return
            var nl = txt.indexOf("\n")
            var firstLine = (nl === -1 ? txt : txt.substring(0, nl)).trim()
            if (firstLine.indexOf("cpu") !== 0) return

            var parts = firstLine.split(/\s+/)
            if (parts.length < 5) return

            var user    = parseFloat(parts[1]) || 0
            var nice    = parseFloat(parts[2]) || 0
            var system  = parseFloat(parts[3]) || 0
            var idle    = parseFloat(parts[4]) || 0
            var iowait  = parts.length > 5 ? (parseFloat(parts[5]) || 0) : 0
            var irq     = parts.length > 6 ? (parseFloat(parts[6]) || 0) : 0
            var softirq = parts.length > 7 ? (parseFloat(parts[7]) || 0) : 0
            var steal   = parts.length > 8 ? (parseFloat(parts[8]) || 0) : 0

            var active = user + nice + system + irq + softirq + steal
            var total = active + idle + iowait

            if (root._prevCpuTotal >= 0) {
                var dTotal = total - root._prevCpuTotal
                var dActive = active - root._prevCpuActive
                if (dTotal > 0 && dActive >= 0) {
                    var pct = Math.max(0, Math.min(100, (dActive / dTotal) * 100))
                    root.cpuPercent = pct
                    root.cpuUsage = pct >= 10 ? Math.round(pct) + "%" : pct.toFixed(1) + "%"
                }
            }
            root._prevCpuTotal = total
            root._prevCpuActive = active
        }
    }

    FileView {
        id: procMemView
        path: "/proc/meminfo"
        printErrors: false
        watchChanges: false
        onLoaded: {
            var txt = procMemView.text()
            if (!txt) return
            var lines = txt.split("\n")
            var totalKb = -1
            var availKb = -1
            var freeKb = 0
            var buffersKb = 0
            var cachedKb = 0
            var reclaimKb = 0

            for (var i = 0; i < lines.length; i++) {
                var line = lines[i]
                if (line.indexOf("MemTotal:") === 0) {
                    totalKb = parseFloat(line.substring(9))
                } else if (line.indexOf("MemAvailable:") === 0) {
                    availKb = parseFloat(line.substring(13))
                } else if (line.indexOf("MemFree:") === 0) {
                    freeKb = parseFloat(line.substring(8)) || 0
                } else if (line.indexOf("Buffers:") === 0) {
                    buffersKb = parseFloat(line.substring(8)) || 0
                } else if (line.indexOf("Cached:") === 0) {
                    cachedKb = parseFloat(line.substring(7)) || 0
                } else if (line.indexOf("SReclaimable:") === 0) {
                    reclaimKb = parseFloat(line.substring(13)) || 0
                }
                if (totalKb > 0 && availKb >= 0) break
            }

            if (totalKb > 0) {
                if (availKb < 0) {
                    availKb = freeKb + buffersKb + cachedKb + reclaimKb
                }
                var usedKb = Math.max(0, totalKb - availKb)
                root.ramPercent = Math.max(0, Math.min(100, (usedKb / totalKb) * 100))
                root.ramUsage = (usedKb / 1048576).toFixed(1) + " / " + (totalKb / 1048576).toFixed(1) + " GB"
            }
        }
    }

    FileView {
        id: cpuTempView
        path: root.cpuTempPath
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(cpuTempView.text().trim())
            if (!isNaN(val)) {
                var c = val / 1000.0
                root.cpuTempC = c
                root.cpuTempText = Math.round(c) + "°C"
                root.hasCpuTemp = true
            }
        }
    }

    FileView {
        id: cpuPowerView
        path: root.cpuPowerPath
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(cpuPowerView.text().trim())
            if (isNaN(val)) return

            if (root.cpuPowerKind === "rapl") {
                var nowMs = Date.now()
                if (root._prevRaplUj >= 0 && root._prevRaplMs > 0) {
                    var dtMs = nowMs - root._prevRaplMs
                    var dUj = val - root._prevRaplUj
                    if (dUj < 0 && root.cpuRaplMaxUj > 0) {
                        dUj += root.cpuRaplMaxUj
                    }
                    if (dtMs > 50 && dUj >= 0) {
                        root.cpuPowerW = dUj / (dtMs * 1000.0)
                        root.hasCpuPower = true
                    }
                }
                root._prevRaplUj = val
                root._prevRaplMs = nowMs
            } else if (root.cpuPowerKind === "hwmon") {
                root.cpuPowerW = val / 1000000.0
                root.hasCpuPower = true
            }
        }
    }

    FileView {
        id: amdBusyView
        path: root.gpuBackend === "amd" ? root.amdBusyPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdBusyView.text().trim())
            if (!isNaN(val)) {
                var pct = Math.max(0, Math.min(100, val))
                root.gpuPercent = pct
                root.gpuUsage = Math.round(pct) + "%"
            }
        }
    }

    FileView {
        id: amdVramUsedView
        path: root.gpuBackend === "amd" ? root.amdVramUsedPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var bytes = parseFloat(amdVramUsedView.text().trim())
            if (!isNaN(bytes)) {
                root._amdVramUsedMb = bytes / 1048576.0
                root._updateAmdVram()
            }
        }
    }

    FileView {
        id: amdVramTotalView
        path: root.gpuBackend === "amd" ? root.amdVramTotalPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var bytes = parseFloat(amdVramTotalView.text().trim())
            if (!isNaN(bytes) && bytes > 0) {
                root._amdVramTotalMb = bytes / 1048576.0
                root._updateAmdVram()
            }
        }
    }

    function _updateAmdVram() {
        if (_amdVramTotalMb > 0) {
            root.vramPercent = Math.max(0, Math.min(100, (_amdVramUsedMb / _amdVramTotalMb) * 100))
            root.vramUsage = (_amdVramUsedMb / 1024).toFixed(1) + " / " + (_amdVramTotalMb / 1024).toFixed(1) + " GB"
        }
    }

    FileView {
        id: amdTempView
        path: root.gpuBackend === "amd" ? root.amdTempPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdTempView.text().trim())
            if (!isNaN(val)) {
                var c = val / 1000.0
                root.gpuTempC = c
                root.gpuTempText = Math.round(c) + "°C"
                root.hasGpuTemp = true
            }
        }
    }

    FileView {
        id: amdPowerView
        path: root.gpuBackend === "amd" ? root.amdPowerPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdPowerView.text().trim())
            if (!isNaN(val)) {
                root.gpuPowerW = val / 1000000.0
                root.hasGpuPower = true
            }
        }
    }

    Process {
        id: nvidiaProc
        running: root.activeViewers > 0 && !SharedState.vramSavingMode && root.gpuBackend === "nvidia"
        command: [
            "nvidia-smi", "-i", "0",
            "--query-gpu=utilization.gpu,memory.used,memory.total,power.draw,power.limit,temperature.gpu",
            "--format=csv,noheader,nounits", "-l", "1"
        ]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.split(",")
                if (parts.length < 6) return

                var gpuVal = parseFloat(parts[0].trim())
                if (!isNaN(gpuVal)) {
                    var gPct = Math.max(0, Math.min(100, gpuVal))
                    root.gpuPercent = gPct
                    root.gpuUsage = Math.round(gPct) + "%"
                }

                var vramUsedMb = parseFloat(parts[1].trim())
                var vramTotalMb = parseFloat(parts[2].trim())
                if (!isNaN(vramUsedMb) && !isNaN(vramTotalMb) && vramTotalMb > 0) {
                    root.vramPercent = Math.max(0, Math.min(100, (vramUsedMb / vramTotalMb) * 100))
                    root.vramUsage = (vramUsedMb / 1024).toFixed(1) + " / " + (vramTotalMb / 1024).toFixed(1) + " GB"
                }

                var pDraw = parseFloat(parts[3].trim())
                var pLimit = parseFloat(parts[4].trim())
                if (!isNaN(pLimit) && pLimit > 0) {
                    root.gpuPowerLimitW = pLimit
                }
                if (!isNaN(pDraw)) {
                    root.gpuPowerW = pDraw
                    root.hasGpuPower = true
                }

                var gTemp = parseFloat(parts[5].trim())
                if (!isNaN(gTemp)) {
                    root.gpuTempC = gTemp
                    root.gpuTempText = Math.round(gTemp) + "°C"
                    root.hasGpuTemp = true
                }
            }
        }
    }
}
