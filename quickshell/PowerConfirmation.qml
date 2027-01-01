import QtQuick

// Per view. Intent never carries over to a different screen or a reopened menu.
Timer {
    property string pending: ""
    signal confirmed(string action)
    interval: 5000
    onTriggered: pending = ""

    function cancel() {
        stop();
        pending = "";
    }

    function request(action, allowConfirm) {
        if (action !== "reboot" && action !== "poweroff") {
            cancel();
            return;
        }
        if (pending === action && running && allowConfirm) {
            cancel();
            confirmed(action);
        } else {
            pending = action;
            restart();
        }
    }
}
