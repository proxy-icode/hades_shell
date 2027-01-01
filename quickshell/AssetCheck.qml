import Quickshell.Io

Process {
    required property string file
    property bool available: false
    command: ["test", "-f", file, "-a", "-r", file]
    onExited: (code, status) => available = !code && !status
}
