import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root
    property bool active: false

    property int cpuPct: 0
    property int memPct: 0
    property string memLabel: "--"
    property int diskPct: 0
    property string diskLabel: "--"
    property int gpuPct: 0
    property string gpuLabel: "--"

    property double prevCpuTotal: 0
    property double prevCpuIdle: 0
    property bool needSecondSample: false

    onActiveChanged: {
        if (active) {
            needSecondSample = (prevCpuTotal === 0);
            if (!pollProc.running) pollProc.running = true;
        } else {
            quickSampleTimer.stop();
        }
    }

    Timer {
        id: pollTimer
        interval: 2000
        repeat: true
        running: root.active
        onTriggered: if (!pollProc.running) pollProc.running = true
    }

    // Grab a fast second /proc/stat sample on first open so CPU % isn't 0% for 2s
    Timer {
        id: quickSampleTimer
        interval: 250
        repeat: false
        onTriggered: if (root.active && !pollProc.running) pollProc.running = true
    }

    Process {
        id: pollProc
        command: [
            "sh", "-c",
            [
                "head -n1 /proc/stat",
                "awk '/^MemTotal:|^MemAvailable:/ {print $1, $2}' /proc/meminfo",
                "df -B1 / | awk 'NR==2 {print \"DISK\", $3, $2}'",
                "gpu=-1",
                "for f in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r \"$f\" ] && gpu=$(cat \"$f\") && break; done",
                "if [ \"$gpu\" = \"-1\" ] && command -v nvidia-smi >/dev/null 2>&1; then gpu=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1); fi",
                "if [ \"$gpu\" = \"-1\" ]; then",
                "  for d in /sys/class/drm/card*; do",
                "    if [ -r \"$d/gt_cur_freq_mhz\" ] && [ -r \"$d/gt_max_freq_mhz\" ]; then",
                "      cur=$(cat \"$d/gt_cur_freq_mhz\"); max=$(cat \"$d/gt_max_freq_mhz\")",
                "      [ \"$max\" -gt 0 ] && gpu=$((cur * 100 / max)) && break",
                "    elif [ -r \"$d/gt/gt0/rps_cur_freq_mhz\" ] && [ -r \"$d/gt/gt0/rps_max_freq_mhz\" ]; then",
                "      cur=$(cat \"$d/gt/gt0/rps_cur_freq_mhz\"); max=$(cat \"$d/gt/gt0/rps_max_freq_mhz\")",
                "      [ \"$max\" -gt 0 ] && gpu=$((cur * 100 / max)) && break",
                "    fi",
                "  done",
                "fi",
                "echo \"GPU $gpu\""
            ].join("\n")
        ]
        stdout: StdioCollector {
            onStreamFinished: root.parseStats(this.text)
        }
    }

    function parseStats(raw) {
        if (!raw) return;
        const lines = raw.trim().split("\n");
        let memTotalKb = 0;
        let memAvailKb = 0;

        for (const line of lines) {
            if (line.startsWith("cpu ")) {
                const nums = line.trim().split(/\s+/).slice(1).map(Number);
                if (nums.length >= 4) {
                    const idle = nums[3] + (nums[4] || 0);
                    const total = nums.reduce((a, b) => a + b, 0);
                    if (prevCpuTotal > 0 && total > prevCpuTotal) {
                        const dTotal = total - prevCpuTotal;
                        const dIdle = idle - prevCpuIdle;
                        cpuPct = Math.max(0, Math.min(100, Math.round((1 - dIdle / dTotal) * 100)));
                    }
                    prevCpuTotal = total;
                    prevCpuIdle = idle;
                }
            } else if (line.startsWith("MemTotal:")) {
                memTotalKb = Number(line.trim().split(/\s+/)[1]) || 0;
            } else if (line.startsWith("MemAvailable:")) {
                memAvailKb = Number(line.trim().split(/\s+/)[1]) || 0;
            } else if (line.startsWith("DISK ")) {
                const p = line.trim().split(/\s+/);
                const used = Number(p[1]) || 0;
                const total = Number(p[2]) || 0;
                if (total > 0) {
                    diskPct = Math.max(0, Math.min(100, Math.round((used / total) * 100)));
                    diskLabel = Math.round(used / 1073741824) + "/" + Math.round(total / 1073741824) + "G";
                }
            } else if (line.startsWith("GPU ")) {
                const val = parseInt(line.trim().split(/\s+/)[1], 10);
                if (!isNaN(val) && val >= 0) {
                    gpuPct = Math.max(0, Math.min(100, val));
                    gpuLabel = gpuPct + "%";
                } else {
                    gpuPct = 0;
                    gpuLabel = "N/A";
                }
            }
        }

        if (memTotalKb > 0) {
            const usedKb = Math.max(0, memTotalKb - memAvailKb);
            memPct = Math.max(0, Math.min(100, Math.round((usedKb / memTotalKb) * 100)));
            memLabel = (usedKb / 1048576).toFixed(1) + "/" + Math.round(memTotalKb / 1048576) + "G";
        }

        if (needSecondSample) {
            needSecondSample = false;
            quickSampleTimer.restart();
        }
    }

    GridLayout {
        anchors.fill: parent
        columns: 2
        columnSpacing: 16
        rowSpacing: 8

        StatCell {
            icon: ""
            label: "CPU"
            valueText: root.cpuPct + "%"
            percent: root.cpuPct
        }

        StatCell {
            icon: "󰋊"
            label: "SSD"
            valueText: root.diskLabel
            percent: root.diskPct
        }

        StatCell {
            icon: ""
            label: "RAM"
            valueText: root.memLabel
            percent: root.memPct
        }

        StatCell {
            icon: "󰢮"
            label: "GPU"
            valueText: root.gpuLabel
            percent: root.gpuPct
        }
    }

    component StatCell: ColumnLayout {
        required property string icon
        required property string label
        required property string valueText
        required property int percent

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.accent
            }

            Text {
                text: label
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Text {
                text: valueText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                color: Theme.muted
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 5
            radius: 3
            color: Theme.surface
            clip: true

            Rectangle {
                height: parent.height
                width: parent.width * (Math.max(0, Math.min(100, percent)) / 100)
                radius: 3
                color: Theme.accent
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }
        }
    }
}
