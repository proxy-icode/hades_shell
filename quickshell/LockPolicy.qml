import QtQuick

// One policy per session. Only the compositor can confirm a secure lock.
QtObject {
    id: root
    required property var backend
    required property var auth
    required property bool suspending

    property bool held: false
    property bool confirmed: false
    readonly property bool secure: held && confirmed
    readonly property bool privateMode: acquiring || held

    // A previous lock's secure flag cannot authorize a new session.
    readonly property Connections lockEvents: Connections {
        target: root.backend
        function onLockStateChanged() { root.syncOwnership(); }
        function onSecureStateChanged() {
            root.confirmed = root.backend.locked && root.backend.secure;
            // The backend may still report locked during the release signal.
            if (!root.confirmed) Qt.callLater(root.syncOwnership);
        }
    }
    onHeldChanged: {
        if (held) return;
        confirmed = false;
        if (acquiring) acquisitionFailed();
    }

    function syncOwnership() {
        held = backend.locked;
    }

    function setLocked(value) {
        backend.locked = value;
        // WlSessionLock can release without emitting lockStateChanged.
        // Read back ownership after the setter returns, even on rejection.
        syncOwnership();
    }

    property bool acquiring: false
    property bool sleepPending: false
    property bool authenticating: false
    property string prompt: ""
    property string errorText: ""
    property string pendingPassword: ""
    signal clearInputs()
    signal suspendReady()

    readonly property Timer acquisitionTimer: Timer {
        interval: 5000
        onTriggered: root.acquisitionFailed()
    }
    readonly property Timer authTimer: Timer {
        interval: 60000
        onTriggered: root.cancelAuth()
    }

    function requestLock(sleep = false) {
        if (suspending || sleepPending) return;
        if (sleep) {
            cancelAuth();
            sleepPending = true;
        }
        if (secure) {
            commitSleep();
            return;
        }
        if (acquiring) return;
        errorText = "";
        acquiring = true;
        acquisitionTimer.restart();
        setLocked(true);
        if (!held && acquiring) acquisitionFailed();
    }

    function acquisitionFailed() {
        acquisitionTimer.stop();
        sleepPending = false;
        acquiring = false;
        errorText = "Lock not confirmed. Check session.";
        // A late compositor acknowledgement must never trigger sleep or unlock.
    }

    function commitSleep() {
        if (!secure || !sleepPending || suspending) return;
        sleepPending = false;
        suspendReady();
    }

    onSecureChanged: {
        if (secure) {
            acquisitionTimer.stop();
            acquiring = false;
            errorText = "";
            commitSleep();
        } else {
            sleepPending = false;
            cancelAuth();
        }
    }

    function cancelAuth() {
        authTimer.stop();
        authenticating = false;
        pendingPassword = "";
        prompt = "";
        clearInputs();
        if (auth.active) auth.abort();
    }

    function submit(value) {
        clearInputs();
        if (!secure || sleepPending || suspending || !value) return;
        if (authenticating) {
            if (!prompt || !auth.responseRequired) return;
            prompt = "";
            authTimer.restart();
            auth.respond(value);
            return;
        }
        if (auth.active) return;
        errorText = "";
        authenticating = true;
        pendingPassword = value;
        authTimer.restart();
        if (!auth.start()) finishAuth(false, true);
    }

    function handlePrompt() {
        if (!authenticating || !auth.responseRequired) return;
        if (pendingPassword && !auth.responseVisible) {
            const password = pendingPassword;
            pendingPassword = "";
            auth.respond(password);
        } else {
            pendingPassword = "";
            clearInputs();
            prompt = auth.message || "Additional response";
        }
    }

    function finishAuth(success, backendError) {
        if (!authenticating) return;
        authTimer.stop();
        authenticating = false;
        pendingPassword = "";
        prompt = "";
        clearInputs();
        if (success && secure && !sleepPending && !suspending) {
            errorText = "";
            setLocked(false);
        } else {
            errorText = backendError ? "Authentication unavailable" : "Authentication failed";
        }
    }
}
