import QtQuick
import QtTest
import "../quickshell"

TestCase {
    name: "PowerConfirmation"
    PowerConfirmation { id: power; interval: 20 }
    SignalSpy { id: actions; target: power; signalName: "confirmed" }

    function test_confirm() {
        power.request("reboot", true);
        power.request("poweroff", true);
        power.request("poweroff", false);
        compare(actions.count, 0);
        power.request("poweroff", true);
        compare(actions.count, 1);
        compare(actions.signalArguments[0][0], "poweroff");
        compare(power.pending, "");
    }

    function test_expireAndCancel() {
        actions.clear();
        power.request("poweroff", true);
        tryCompare(power, "pending", "");
        power.request("poweroff", true);
        power.cancel();
        power.request("poweroff", true);
        power.request("invalid", true);
        compare(actions.count, 0);
        compare(power.pending, "");
    }
}
