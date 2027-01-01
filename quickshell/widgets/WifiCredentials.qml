import QtQuick
import Quickshell.Networking

// Loaded only while the menu is open. Never pass a PSK to a child process.
Item {
    id: root
    property var pending: null
    signal finished(bool success)

    function findNetwork(ssid) {
        let match = null;
        for (const device of Networking.devices.values) {
            if (device.type !== DeviceType.Wifi) continue;
            for (const network of device.networks.values) {
                if (network.name !== ssid) continue;
                // The existing CLI scan merges adapters by SSID. Don't guess.
                if (match) return null;
                match = network;
            }
        }
        if (!match || ![WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk,
                        WifiSecurityType.Sae].includes(match.security)) return null;
        return match;
    }

    function join(network, password) {
        if (pending || !network || network.stateChanging || !password) return false;
        pending = network;
        deadline.restart();
        network.connectWithPsk(password);
        return true;
    }

    function finish(success) {
        deadline.stop();
        pending = null;
        finished(success);
    }

    Timer { id: deadline; interval: 30000; onTriggered: root.finish(false) }
    Connections {
        target: root.pending
        function onConnectionFailed() { root.finish(false); }
        function onConnectedChanged() {
            if (root.pending?.connected) root.finish(true);
        }
    }
}
