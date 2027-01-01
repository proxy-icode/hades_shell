pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "Schedule.js" as Schedule

Singleton {
    id: clock
    property double now: Date.now()
    property double deadline: 0
    property int paused: 0
    readonly property int remaining: deadline ? Math.max(0, Math.ceil((deadline-now)/1000)) : paused
    property double started: 0
    property double elapsed: 0
    readonly property int seconds: Math.max(0, Math.floor((elapsed + (started ? now-started : 0))/1000))
    property var laps: []
    property var alarms: []
    property var alerts: []
    property var snoozes: []
    readonly property bool ringing: alerts.length > 0
    property int offset: new Date().getTimezoneOffset()
    property string error: ""

    function add(sec) {
        if (deadline) deadline += sec*1000;
        else paused += sec;
    }
    function toggleTimer() {
        now = Date.now();
        if (deadline) { paused = Math.max(0, Math.ceil((deadline-now)/1000)); deadline = 0; }
        else if (paused) { deadline = now + paused*1000; paused = 0; }
    }
    function toggleWatch() {
        now = Date.now();
        if (started) { elapsed += now-started; started = 0; }
        else started = now;
    }
    function lap() {
        if (started) laps = [elapsed + Date.now()-started].concat(laps);
    }
    function resetWatch() { started = 0; elapsed = 0; laps = []; }

    FileView {
        id: store
        path: Quickshell.statePath("alarms.json")
        atomicWrites: true
        blockLoading: true
        printErrors: false
        onSaveFailed: clock.error = "Could not save alarms"
    }
    Component.onCompleted: {
        try {
            const data = JSON.parse(store.text() || "[]");
            alarms = data.filter(a => a && Number.isInteger(a.hour) && a.hour >= 0 && a.hour < 24
                && Number.isInteger(a.minute) && a.minute >= 0 && a.minute < 60
                && typeof a.label === "string" && Number.isFinite(a.due));
            tick();
        } catch (e) { error = "Cannot read alarms"; }
    }
    function save(list) {
        alarms = list;
        error = "";
        store.setText(JSON.stringify(list));
    }
    function edit(index, alarm) {
        const list = alarms.slice();
        if (alarm) {
            const due = alarm.enabled ? Schedule.next(alarm, Date.now()) : 0;
            list[index < 0 ? list.length : index] = Object.assign({}, alarm, {due:due});
        } else list.splice(index,1);
        save(list);
    }
    function fire(label, due) {
        if (now-due >= 60000) {
            Quickshell.execDetached(["notify-send","-a","Clock","Missed alarm",Qt.formatTime(new Date(due),"HH:mm")]);
            return;
        }
        alerts = alerts.concat([label]);
    }
    function dismiss(snooze) {
        if (!ringing) return;
        if (snooze) snoozes = snoozes.concat([{label:alerts[0], due:Date.now()+300000}]);
        alerts = alerts.slice(1);
    }
    function tick() {
        now = Date.now();
        const zone = new Date(now).getTimezoneOffset();
        const changed = zone !== offset;
        offset = zone;
        if (deadline && now >= deadline) {
            deadline = 0;
            fire("Timer finished",now);
            Quickshell.execDetached(["notify-send","-a","Timer","Timer finished"]);
        }
        if (snoozes.some(a => a.due <= now)) {
            for (const a of snoozes) if (a.due <= now) fire(a.label,a.due);
            snoozes = snoozes.filter(a => a.due > now);
        }
        if (!changed && !alarms.some(a => a.enabled && a.due <= now)) return;
        save(alarms.map(a => {
            if (!a.enabled || (!changed && a.due > now)) return a;
            const due = a.due <= now;
            if (due) fire(a.label || "Alarm",a.due);
            const enabled = !due || !!a.days;
            return Object.assign({},a,{enabled:enabled,due:enabled ? Schedule.next(a,now) : 0});
        }));
    }
    Timer {
        interval: 1000
        repeat: true
        running: !!clock.deadline || !!clock.started || clock.snoozes.length > 0 || clock.alarms.some(a => a.enabled)
        onTriggered: clock.tick()
    }
    Process {
        id: bell
        command: ["pw-play","/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
    }
    Timer {
        interval: 3500
        triggeredOnStart: true
        repeat: true
        running: clock.ringing
        onTriggered: if (!bell.running) bell.running = true
    }
    onRingingChanged: if (!ringing) bell.running = false
}
