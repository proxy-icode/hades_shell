pragma Singleton
import QtQuick
import "BatteryMetrics.js" as Metrics
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root
    // auto, lenovo, threshold or disabled
    readonly property string mode: "auto"
    readonly property int limit: 80
    readonly property var battery: UPower.displayDevice
    readonly property bool present: battery?.isPresent ?? false
    readonly property int pct: present ? Math.round(battery.percentage * 100) : 0
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    readonly property var packs: UPower.devices.values.filter(b => b.isLaptopBattery && b.isPresent)
    readonly property var physical: packs[0] ?? null
    readonly property var sample: control.packs?.[physical?.nativePath] ?? null
    readonly property real health: physical?.healthSupported && physical.healthPercentage > 0
        ? physical.healthPercentage : (sample?.health ?? -1)
    readonly property bool discharging: battery?.state === UPowerDeviceState.Discharging
    readonly property string status: Metrics.status(charging, discharging,
        battery?.state === UPowerDeviceState.FullyCharged, !UPower.onBattery, enabled)
    readonly property real watts: Metrics.watts(packs.length === 1 ? physical.changeRate : battery?.changeRate,
        packs.length === 1 ? sample?.watts : null, charging || discharging)
    readonly property int profile: PowerProfiles.profile
    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(
        PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
    property bool caffeine: false
    property var control: ({kind:"none", value:-1, cycles:-1})
    property string error: ""
    readonly property bool busy: writer.running || scan.running
    readonly property bool enabled: control.kind === "lenovo" ? control.value === 1
        : control.kind === "threshold" && control.value < 100

    function refresh() { if (!busy) scan.running = true; }
    function toggle() {
        if (busy || control.kind === "none") return;
        if (!control.installed) {
            error = "Install hades-charge first";
            return;
        }
        error = "";
        const target = control.kind === "lenovo" ? (enabled ? 0 : 1) : (enabled ? 100 : limit);
        writer.exec(["/usr/bin/pkexec", "--disable-internal-agent", "/usr/local/libexec/hades-charge",
                     control.kind, String(control.value), String(target)]);
    }
    function setProfile(index) { PowerProfiles.profile = profiles[index]; }

    Process {
        running: root.caffeine
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Hades", "--why=Caffeine", "sleep", "infinity"]
    }
    Process {
        id: scan
        command: ["python3", "-I", Quickshell.shellPath("helpers/charge.py"), root.mode]
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (code === 0) root.control = JSON.parse(output.text);
            else root.error = "Cannot read charge controls";
        }
    }
    Process {
        id: writer
        onExited: code => {
            root.error = code === 0 ? "" : code === 126 ? "Authentication cancelled" : "Check charge helper or permissions";
            Qt.callLater(root.refresh);
        }
    }
}
