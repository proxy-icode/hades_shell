import QtQuick
import QtTest
import "../quickshell"

TestCase {
    name: "LockPolicy"
    QtObject {
        id: compositor
        // WlSessionLock emits these signals instead of lockedChanged/secureChanged.
        signal lockStateChanged()
        signal secureStateChanged()
        onLockedChanged: lockStateChanged()
        onSecureChanged: secureStateChanged()
        property bool locked: false
        property bool secure: false
    }
    QtObject {
        id: pam
        property bool active: false
        property bool available: true
        property bool responseVisible: false
        property bool responseRequired: true
        property string message: "Verification code"
        property var responses: []
        function start() { active = available; return active; }
        function abort() { active = false; }
        function respond(value) { responses.push(value); }
    }
    LockPolicy {
        id: policy
        backend: compositor
        auth: pam
        suspending: false
        onSuspendReady: suspending = true
    }
    SignalSpy { id: sleep; target: policy; signalName: "suspendReady" }
    SignalSpy { id: clear; target: policy; signalName: "clearInputs" }

    function init() {
        policy.cancelAuth();
        policy.acquisitionTimer.stop();
        policy.acquiring = false;
        policy.sleepPending = false;
        policy.suspending = false;
        compositor.secure = false;
        compositor.locked = false;
        pam.available = true;
        pam.responses = [];
        pam.responseVisible = false;
        sleep.clear();
        clear.clear();
    }
    function test_repeatAndDelay() {
        policy.requestLock();
        policy.requestLock(true);
        policy.requestLock(true);
        verify(policy.privateMode);
        compare(sleep.count, 0);
        policy.submit("too early");
        verify(!pam.active);
        compositor.secure = true;
        policy.requestLock(true);
        compare(sleep.count, 1);
        verify(!policy.sleepPending);
        policy.submit("during sleep");
        verify(!pam.active);
    }
    function test_timeout() {
        policy.requestLock(true);
        policy.acquisitionTimer.triggered();
        verify(policy.errorText.length > 0);
        compositor.secure = true;
        compare(sleep.count, 0);
        verify(compositor.locked);
        policy.requestLock(true);
        compare(sleep.count, 1);
    }
    function test_rejection() {
        policy.requestLock(true);
        compositor.locked = false;
        verify(!policy.sleepPending);
        verify(!policy.privateMode);
        compare(sleep.count, 0);
        policy.requestLock();
        compositor.secure = true;
        compare(sleep.count, 0);
    }
    function test_authentication() {
        policy.requestLock();
        compositor.secure = true;
        pam.available = false;
        policy.submit("dummy");
        verify(!policy.authenticating);
        compare(policy.pendingPassword, "");
        verify(compositor.locked);
        pam.available = true;
        policy.submit("first");
        policy.submit("duplicate");
        policy.handlePrompt();
        compare(policy.pendingPassword, "");
        policy.handlePrompt();
        compare(pam.responses, ["first"]);
        policy.submit("second");
        compare(pam.responses, ["first", "second"]);
        pam.active = false;
        policy.finishAuth(false, false);
        verify(compositor.locked);
        verify(clear.count >= 4);
        policy.submit("dummy");
        policy.handlePrompt();
        pam.active = false;
        policy.finishAuth(true, false);
        verify(!compositor.locked);
    }
    function test_cancelAndTimeout() {
        policy.requestLock();
        compositor.secure = true;
        pam.responseVisible = true;
        policy.submit("dummy");
        policy.handlePrompt();
        compare(pam.responses, []);
        policy.authTimer.triggered();
        verify(!pam.active);
        compare(policy.pendingPassword, "");
        policy.finishAuth(true, false);
        verify(compositor.locked);
        policy.submit("dummy");
        policy.requestLock(true);
        policy.finishAuth(true, false);
        verify(compositor.locked);
        compare(sleep.count, 1);
    }
}
