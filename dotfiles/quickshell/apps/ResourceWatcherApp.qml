import QtQuick
import QtQuick.Layouts
import Quickshell.Io

import "../elements"

Rectangle {
    id: sysmonPanel

    property real targetWidth: 232
    property real cornerSize: Theme.inverseRadiusBase(targetWidth)
    property real cardBodyHeight: 296
    property real targetHeight: cardBodyHeight + Theme.cardMargin * 2 + cornerSize * 2
    property bool expanded: false
    property string screenName: ""
    readonly property Item activeRegion: (expanded || implicitWidth > 0.5) ? containerRect : null

    color: "transparent"
    clip: true

    // Slide horizontally from the right screen edge
    implicitWidth: expanded ? targetWidth : 0
    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.horizontalDuration; easing.type: Easing.OutQuint }
    }
    implicitHeight: targetHeight

    IpcHandler {
        target: "sysmon-" + sysmonPanel.screenName
        function toggle(): void {
            if (sysmonPanel.expanded) {
                sysmonPanel.expanded = false;
            } else if (!SharedState.vramSavingMode) {
                sysmonPanel.expanded = true;
            }
        }
    }

    // ── Discovered Hardware Sensor Paths ─────────────────────────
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

    // ── Live Metric State ────────────────────────────────────────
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

    // Delta-calculation baselines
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
            return Math.round(cpuPowerW + gpuPowerW) + " W";
        }
        if (hasGpuPower) {
            if (gpuPowerLimitW > 0) {
                return Math.round(gpuPowerW) + " / " + Math.round(gpuPowerLimitW) + " W";
            }
            return Math.round(gpuPowerW) + " W";
        }
        if (hasCpuPower) {
            return Math.round(cpuPowerW) + " W";
        }
        return "-- W";
    }

    readonly property real powerPercent: {
        if (hasGpuPower && gpuPowerLimitW > 0) {
            var refW = hasCpuPower ? (cpuPowerW + gpuPowerW) : gpuPowerW;
            var refMax = hasCpuPower ? (gpuPowerLimitW + 65) : gpuPowerLimitW;
            return Math.max(0, Math.min(100, (refW / refMax) * 100));
        }
        if (hasCpuPower) {
            return Math.max(0, Math.min(100, (cpuPowerW / 65) * 100));
        }
        return 0;
    }

    function loadColor(pct, baseColor) {
        if (pct >= 90) return Theme.statusRed;
        if (pct >= 75) return Theme.statusYellow;
        return baseColor;
    }

    function tempColor(tempC, baseColor) {
        if (tempC >= 85) return Theme.statusRed;
        if (tempC >= 72) return Theme.statusYellow;
        return baseColor;
    }

    function sampleSysfs() {
        procStatView.reload();
        procMemView.reload();
        if (cpuTempPath !== "") cpuTempView.reload();
        if (cpuPowerPath !== "") cpuPowerView.reload();
        if (gpuBackend === "amd") {
            if (amdBusyPath !== "") amdBusyView.reload();
            if (amdVramUsedPath !== "") amdVramUsedView.reload();
            if (amdVramTotalPath !== "") amdVramTotalView.reload();
            if (amdTempPath !== "") amdTempView.reload();
            if (amdPowerPath !== "") amdPowerView.reload();
        }
    }

    onExpandedChanged: {
        if (expanded) {
            _prevCpuTotal = -1;
            _prevCpuActive = -1;
            _prevRaplUj = -1;
            _prevRaplMs = -1;
            if (!SharedState.vramSavingMode) {
                sampleSysfs();
                warmupTimer.restart();
            }
        } else {
            warmupTimer.stop();
            _prevCpuTotal = -1;
            _prevCpuActive = -1;
            _prevRaplUj = -1;
            _prevRaplMs = -1;
        }
    }

    Timer {
        id: warmupTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (sysmonPanel.expanded && !SharedState.vramSavingMode) {
                sysmonPanel.sampleSysfs();
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 1000
        running: sysmonPanel.expanded && !SharedState.vramSavingMode
        repeat: true
        onTriggered: sysmonPanel.sampleSysfs()
    }

    Component.onCompleted: {
        sensorDiscoveryProc.running = true;
    }

    // ── One-Time Hardware Sensor Discovery ───────────────────────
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
                var lines = text.trim().split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i];
                    var eq = line.indexOf("=");
                    if (eq === -1) continue;
                    var key = line.substring(0, eq).trim();
                    var val = line.substring(eq + 1).trim();
                    if (key === "CPU_TEMP") sysmonPanel.cpuTempPath = val;
                    else if (key === "CPU_PWR_KIND") sysmonPanel.cpuPowerKind = val;
                    else if (key === "CPU_PWR_PATH") sysmonPanel.cpuPowerPath = val;
                    else if (key === "CPU_RAPL_MAX") {
                        var maxVal = parseFloat(val);
                        sysmonPanel.cpuRaplMaxUj = isNaN(maxVal) ? 0 : maxVal;
                    }
                    else if (key === "GPU_BACKEND") sysmonPanel.gpuBackend = val;
                    else if (key === "AMD_BUSY") sysmonPanel.amdBusyPath = val;
                    else if (key === "AMD_VRAM_USED") sysmonPanel.amdVramUsedPath = val;
                    else if (key === "AMD_VRAM_TOTAL") sysmonPanel.amdVramTotalPath = val;
                    else if (key === "AMD_TEMP") sysmonPanel.amdTempPath = val;
                    else if (key === "AMD_PWR") sysmonPanel.amdPowerPath = val;
                }
                if (sysmonPanel.expanded && !SharedState.vramSavingMode) {
                    sysmonPanel.sampleSysfs();
                }
            }
        }
    }

    // ── Zero-Fork Native FileView Readers ────────────────────────
    FileView {
        id: procStatView
        path: "/proc/stat"
        printErrors: false
        watchChanges: false
        onLoaded: {
            var txt = procStatView.text();
            if (!txt) return;
            var nl = txt.indexOf("\n");
            var firstLine = (nl === -1 ? txt : txt.substring(0, nl)).trim();
            if (firstLine.indexOf("cpu") !== 0) return;

            var parts = firstLine.split(/\s+/);
            if (parts.length < 5) return;

            var user    = parseFloat(parts[1]) || 0;
            var nice    = parseFloat(parts[2]) || 0;
            var system  = parseFloat(parts[3]) || 0;
            var idle    = parseFloat(parts[4]) || 0;
            var iowait  = parts.length > 5 ? (parseFloat(parts[5]) || 0) : 0;
            var irq     = parts.length > 6 ? (parseFloat(parts[6]) || 0) : 0;
            var softirq = parts.length > 7 ? (parseFloat(parts[7]) || 0) : 0;
            var steal   = parts.length > 8 ? (parseFloat(parts[8]) || 0) : 0;

            var active = user + nice + system + irq + softirq + steal;
            var total = active + idle + iowait;

            if (sysmonPanel._prevCpuTotal >= 0) {
                var dTotal = total - sysmonPanel._prevCpuTotal;
                var dActive = active - sysmonPanel._prevCpuActive;
                if (dTotal > 0 && dActive >= 0) {
                    var pct = Math.max(0, Math.min(100, (dActive / dTotal) * 100));
                    sysmonPanel.cpuPercent = pct;
                    sysmonPanel.cpuUsage = pct >= 10 ? Math.round(pct) + "%" : pct.toFixed(1) + "%";
                }
            }
            sysmonPanel._prevCpuTotal = total;
            sysmonPanel._prevCpuActive = active;
        }
    }

    FileView {
        id: procMemView
        path: "/proc/meminfo"
        printErrors: false
        watchChanges: false
        onLoaded: {
            var txt = procMemView.text();
            if (!txt) return;
            var lines = txt.split("\n");
            var totalKb = -1;
            var availKb = -1;
            var freeKb = 0;
            var buffersKb = 0;
            var cachedKb = 0;
            var reclaimKb = 0;

            for (var i = 0; i < lines.length; i++) {
                var line = lines[i];
                if (line.indexOf("MemTotal:") === 0) {
                    totalKb = parseFloat(line.substring(9));
                } else if (line.indexOf("MemAvailable:") === 0) {
                    availKb = parseFloat(line.substring(13));
                } else if (line.indexOf("MemFree:") === 0) {
                    freeKb = parseFloat(line.substring(8)) || 0;
                } else if (line.indexOf("Buffers:") === 0) {
                    buffersKb = parseFloat(line.substring(8)) || 0;
                } else if (line.indexOf("Cached:") === 0) {
                    cachedKb = parseFloat(line.substring(7)) || 0;
                } else if (line.indexOf("SReclaimable:") === 0) {
                    reclaimKb = parseFloat(line.substring(13)) || 0;
                }
                if (totalKb > 0 && availKb >= 0) break;
            }

            if (totalKb > 0) {
                if (availKb < 0) {
                    availKb = freeKb + buffersKb + cachedKb + reclaimKb;
                }
                var usedKb = Math.max(0, totalKb - availKb);
                sysmonPanel.ramPercent = Math.max(0, Math.min(100, (usedKb / totalKb) * 100));
                sysmonPanel.ramUsage = (usedKb / 1048576).toFixed(1) + " / " + (totalKb / 1048576).toFixed(1) + " GB";
            }
        }
    }

    FileView {
        id: cpuTempView
        path: sysmonPanel.cpuTempPath
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(cpuTempView.text().trim());
            if (!isNaN(val)) {
                var c = val / 1000.0;
                sysmonPanel.cpuTempC = c;
                sysmonPanel.cpuTempText = Math.round(c) + "°C";
                sysmonPanel.hasCpuTemp = true;
            }
        }
    }

    FileView {
        id: cpuPowerView
        path: sysmonPanel.cpuPowerPath
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(cpuPowerView.text().trim());
            if (isNaN(val)) return;

            if (sysmonPanel.cpuPowerKind === "rapl") {
                var nowMs = Date.now();
                if (sysmonPanel._prevRaplUj >= 0 && sysmonPanel._prevRaplMs > 0) {
                    var dtMs = nowMs - sysmonPanel._prevRaplMs;
                    var dUj = val - sysmonPanel._prevRaplUj;
                    if (dUj < 0 && sysmonPanel.cpuRaplMaxUj > 0) {
                        dUj += sysmonPanel.cpuRaplMaxUj;
                    }
                    if (dtMs > 50 && dUj >= 0) {
                        sysmonPanel.cpuPowerW = dUj / (dtMs * 1000.0);
                        sysmonPanel.hasCpuPower = true;
                    }
                }
                sysmonPanel._prevRaplUj = val;
                sysmonPanel._prevRaplMs = nowMs;
            } else if (sysmonPanel.cpuPowerKind === "hwmon") {
                sysmonPanel.cpuPowerW = val / 1000000.0;
                sysmonPanel.hasCpuPower = true;
            }
        }
    }

    // ── AMD Sysfs GPU Fallback Readers ───────────────────────────
    FileView {
        id: amdBusyView
        path: sysmonPanel.gpuBackend === "amd" ? sysmonPanel.amdBusyPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdBusyView.text().trim());
            if (!isNaN(val)) {
                var pct = Math.max(0, Math.min(100, val));
                sysmonPanel.gpuPercent = pct;
                sysmonPanel.gpuUsage = Math.round(pct) + "%";
            }
        }
    }

    FileView {
        id: amdVramUsedView
        path: sysmonPanel.gpuBackend === "amd" ? sysmonPanel.amdVramUsedPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var bytes = parseFloat(amdVramUsedView.text().trim());
            if (!isNaN(bytes)) {
                sysmonPanel._amdVramUsedMb = bytes / 1048576.0;
                sysmonPanel._updateAmdVram();
            }
        }
    }

    FileView {
        id: amdVramTotalView
        path: sysmonPanel.gpuBackend === "amd" ? sysmonPanel.amdVramTotalPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var bytes = parseFloat(amdVramTotalView.text().trim());
            if (!isNaN(bytes) && bytes > 0) {
                sysmonPanel._amdVramTotalMb = bytes / 1048576.0;
                sysmonPanel._updateAmdVram();
            }
        }
    }

    function _updateAmdVram() {
        if (_amdVramTotalMb > 0) {
            sysmonPanel.vramPercent = Math.max(0, Math.min(100, (_amdVramUsedMb / _amdVramTotalMb) * 100));
            sysmonPanel.vramUsage = (_amdVramUsedMb / 1024).toFixed(1) + " / " + (_amdVramTotalMb / 1024).toFixed(1) + " GB";
        }
    }

    FileView {
        id: amdTempView
        path: sysmonPanel.gpuBackend === "amd" ? sysmonPanel.amdTempPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdTempView.text().trim());
            if (!isNaN(val)) {
                var c = val / 1000.0;
                sysmonPanel.gpuTempC = c;
                sysmonPanel.gpuTempText = Math.round(c) + "°C";
                sysmonPanel.hasGpuTemp = true;
            }
        }
    }

    FileView {
        id: amdPowerView
        path: sysmonPanel.gpuBackend === "amd" ? sysmonPanel.amdPowerPath : ""
        printErrors: false
        watchChanges: false
        onLoaded: {
            var val = parseFloat(amdPowerView.text().trim());
            if (!isNaN(val)) {
                sysmonPanel.gpuPowerW = val / 1000000.0;
                sysmonPanel.hasGpuPower = true;
            }
        }
    }

    // ── Persistent Streaming NVIDIA Telemetry ────────────────────
    Process {
        id: nvidiaProc
        running: sysmonPanel.expanded && !SharedState.vramSavingMode && sysmonPanel.gpuBackend === "nvidia"
        command: [
            "nvidia-smi", "-i", "0",
            "--query-gpu=utilization.gpu,memory.used,memory.total,power.draw,power.limit,temperature.gpu",
            "--format=csv,noheader,nounits", "-l", "1"
        ]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.split(",");
                if (parts.length < 6) return;

                var gpuVal = parseFloat(parts[0].trim());
                if (!isNaN(gpuVal)) {
                    var gPct = Math.max(0, Math.min(100, gpuVal));
                    sysmonPanel.gpuPercent = gPct;
                    sysmonPanel.gpuUsage = Math.round(gPct) + "%";
                }

                var vramUsedMb = parseFloat(parts[1].trim());
                var vramTotalMb = parseFloat(parts[2].trim());
                if (!isNaN(vramUsedMb) && !isNaN(vramTotalMb) && vramTotalMb > 0) {
                    sysmonPanel.vramPercent = Math.max(0, Math.min(100, (vramUsedMb / vramTotalMb) * 100));
                    sysmonPanel.vramUsage = (vramUsedMb / 1024).toFixed(1) + " / " + (vramTotalMb / 1024).toFixed(1) + " GB";
                }

                var pDraw = parseFloat(parts[3].trim());
                var pLimit = parseFloat(parts[4].trim());
                if (!isNaN(pLimit) && pLimit > 0) {
                    sysmonPanel.gpuPowerLimitW = pLimit;
                }
                if (!isNaN(pDraw)) {
                    sysmonPanel.gpuPowerW = pDraw;
                    sysmonPanel.hasGpuPower = true;
                }

                var gTemp = parseFloat(parts[5].trim());
                if (!isNaN(gTemp)) {
                    sysmonPanel.gpuTempC = gTemp;
                    sysmonPanel.gpuTempText = Math.round(gTemp) + "°C";
                    sysmonPanel.hasGpuTemp = true;
                }
            }
        }
    }

    // ── Side Drawer UI ───────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        InverseRadius {
            cornerPosition: "bottomRight"
            sideAxis: "horizontal"
            sideLength: sysmonPanel.targetWidth
            sideMaxLength: sysmonPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: sysmonPanel.expanded
            expandingV: sysmonPanel.expanded
            animationDuration: Theme.horizontalDuration
        }

        Rectangle {
            id: containerRect
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, Theme.moduleOpacity)

            topLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            bottomLeftRadius: Theme.expandedModuleRadius - Theme.pillExpandedMargin
            topRightRadius: 0
            bottomRightRadius: 0

            clip: true
            visible: sysmonPanel.expanded || sysmonPanel.implicitWidth > 0.5

            BaseCard {
                id: mainCard
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                    margins: Theme.cardMargin
                }
                width: sysmonPanel.targetWidth - Theme.cardMargin * 2
                hasHeader: true
                headerIcon: "󱊖"
                headerTitle: "Monitor"

                headerControls: [
                    HeaderButton {
                        icon: "󰅖"
                        iconSize: Theme.fontSize + 1
                        onClicked: sysmonPanel.expanded = false
                    }
                ]

                ColumnLayout {
                    anchors {
                        top: mainCard.headerBar.bottom
                        left: parent.left
                        right: parent.right
                        margins: Theme.cardPadding
                    }
                    spacing: 6

                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            id: tile
                            required property int index

                            readonly property string metricIcon: {
                                if (index === 0) return "";
                                if (index === 1) return "";
                                if (index === 2) return "󰢮";
                                if (index === 3) return "󰍛";
                                return "";
                            }
                            readonly property string metricLabel: {
                                if (index === 0) return "CPU";
                                if (index === 1) return "RAM";
                                if (index === 2) return "GPU";
                                if (index === 3) return "VRAM";
                                return sysmonPanel.powerLabel;
                            }
                            readonly property string metricBadge: {
                                if (index === 0) return sysmonPanel.hasCpuTemp ? sysmonPanel.cpuTempText : "";
                                if (index === 1) return Math.round(sysmonPanel.ramPercent) + "%";
                                if (index === 2) return sysmonPanel.hasGpuTemp ? sysmonPanel.gpuTempText : "";
                                if (index === 3) return Math.round(sysmonPanel.vramPercent) + "%";
                                return sysmonPanel.powerSubtext;
                            }
                            readonly property string metricValue: {
                                if (index === 0) return sysmonPanel.cpuUsage;
                                if (index === 1) return sysmonPanel.ramUsage;
                                if (index === 2) return sysmonPanel.gpuUsage;
                                if (index === 3) return sysmonPanel.vramUsage;
                                return sysmonPanel.powerValue;
                            }
                            readonly property real metricPercent: {
                                if (index === 0) return sysmonPanel.cpuPercent;
                                if (index === 1) return sysmonPanel.ramPercent;
                                if (index === 2) return sysmonPanel.gpuPercent;
                                if (index === 3) return sysmonPanel.vramPercent;
                                return sysmonPanel.powerPercent;
                            }
                            readonly property color baseAccent: {
                                if (index === 0) return Theme.statusBlue;
                                if (index === 2) return Theme.statusGreen;
                                if (index === 4) return Theme.statusYellow;
                                return Theme.palettePaper;
                            }
                            readonly property color accentColor: sysmonPanel.loadColor(metricPercent, baseAccent)
                            readonly property color badgeColor: {
                                if (index === 0 && sysmonPanel.hasCpuTemp) return sysmonPanel.tempColor(sysmonPanel.cpuTempC, Theme.textPrimary);
                                if (index === 2 && sysmonPanel.hasGpuTemp) return sysmonPanel.tempColor(sysmonPanel.gpuTempC, Theme.textPrimary);
                                return Theme.textPrimary;
                            }
                            readonly property real badgeOpacity: {
                                if ((index === 0 && sysmonPanel.hasCpuTemp && sysmonPanel.cpuTempC >= 72)
                                    || (index === 2 && sysmonPanel.hasGpuTemp && sysmonPanel.gpuTempC >= 72)) {
                                    return 0.95;
                                }
                                return 0.55;
                            }

                            Layout.fillWidth: true
                            implicitHeight: 42
                            radius: Theme.cardItemRadius
                            color: Theme.glassColor(accentColor, 0.08, 0.30)
                            border.width: 1
                            border.color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.22)

                            Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 9
                                    rightMargin: 9
                                    topMargin: 6
                                    bottomMargin: 7
                                }
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Text {
                                        text: tile.metricIcon
                                        color: tile.accentColor
                                        font.family: Theme.font
                                        font.pixelSize: 13
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Text {
                                        text: tile.metricLabel
                                        color: Theme.textPrimary
                                        opacity: 0.72
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        font.bold: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Text {
                                        visible: tile.metricBadge !== ""
                                        text: tile.metricBadge
                                        color: tile.badgeColor
                                        opacity: tile.badgeOpacity
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: tile.metricValue
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        font.bold: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 4
                                    radius: 2
                                    color: Qt.rgba(Theme.paletteInk.r, Theme.paletteInk.g, Theme.paletteInk.b, 0.55)
                                    clip: true

                                    Rectangle {
                                        anchors {
                                            left: parent.left
                                            top: parent.top
                                            bottom: parent.bottom
                                        }
                                        width: parent.width * Math.max(0, Math.min(1, tile.metricPercent / 100))
                                        radius: 2
                                        color: tile.accentColor

                                        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                        Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        InverseRadius {
            cornerPosition: "topRight"
            sideAxis: "horizontal"
            sideLength: sysmonPanel.targetWidth
            sideMaxLength: sysmonPanel.targetWidth - containerRect.topLeftRadius
            color: containerRect.color
            Layout.alignment: Qt.AlignRight
            expandingH: sysmonPanel.expanded
            expandingV: sysmonPanel.expanded
            animationDuration: Theme.horizontalDuration
        }
    }
}
