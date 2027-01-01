import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: panel
    signal back()
    property int editing: -2
    // Avoid applying a stale list index after a change on another output.
    Connections {
        target: ClockService
        function onAlarmsChanged() { if (panel.editing >= 0) panel.editing = -2; }
    }
    onEditingChanged: if (editing === -2) { label.focus = false; label.clear(); }
    property int hour
    property int minute
    property int days
    function begin(i) {
        const a = ClockService.alarms[i];
        hour = a?.hour ?? 7;
        minute = a?.minute ?? 0;
        days = a?.days ?? 0;
        label.text = a?.label ?? "";
        editing = i;
        label.forceActiveFocus();
    }
    function pad(n) { return String(n).padStart(2,"0"); }
    function repeatText(mask) {
        return mask ? Array.from("SMTWTFS").map((c,i) => mask & (1<<i) ? c : "·").join("") : "Once";
    }
    RowLayout {
        ClockButton { caption: "‹ Back"; onClicked: panel.editing === -2 ? panel.back() : panel.editing = -2 }
        Text { text: ClockService.error || "Alarms"; color: Theme.text; font.family: Theme.fontFamily }
        Item { Layout.fillWidth: true }
        ClockButton {
            selected: true
            caption: panel.editing === -2 ? "+ Add" : "Save"
            onClicked: {
                if (panel.editing === -2) { panel.begin(-1); return; }
                ClockService.edit(panel.editing, {hour:panel.hour, minute:panel.minute,
                    days:panel.days, label:label.text.trim(), enabled:true});
                panel.editing = -2;
            }
        }
    }
    ListView {
        visible: panel.editing === -2
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        model: ClockService.alarms
        spacing: 4
        delegate: RowLayout {
            required property var modelData
            required property int index
            width: ListView.view.width
            ClockButton {
                caption: panel.pad(modelData.hour)+":"+panel.pad(modelData.minute)
                onClicked: panel.begin(index)
            }
            Text {
                textFormat: Text.PlainText
                text: modelData.label || "Alarm"
                color: Theme.text
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
            Text { text: panel.repeatText(modelData.days); color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 11 }
            ClockButton {
                caption: modelData.enabled ? "On" : "Off"
                selected: modelData.enabled
                onClicked: ClockService.edit(index,Object.assign({},modelData,{enabled:!modelData.enabled}))
            }
        }
        Text { anchors.centerIn: parent; visible: parent.count === 0; color: Theme.muted; text: "No alarms yet" }
    }
    ColumnLayout {
        visible: panel.editing !== -2
        Layout.fillWidth: true
        RowLayout {
            ClockButton { caption: "−"; onClicked: panel.hour = (panel.hour+23)%24 }
            Text { text: panel.pad(panel.hour); color: Theme.text; font.pixelSize: 18 }
            ClockButton { caption: "+"; onClicked: panel.hour = (panel.hour+1)%24 }
            Text { text: ":"; color: Theme.muted }
            ClockButton { caption: "−"; onClicked: panel.minute = (panel.minute+59)%60 }
            Text { text: panel.pad(panel.minute); color: Theme.text; font.pixelSize: 18 }
            ClockButton { caption: "+"; onClicked: panel.minute = (panel.minute+1)%60 }
            ClockButton { caption: "+5"; onClicked: panel.minute = (panel.minute+5)%60 }
            Item { Layout.fillWidth: true }
            ClockButton {
                visible: panel.editing >= 0
                caption: "Delete"
                onClicked: { ClockService.edit(panel.editing,null); panel.editing = -2; }
            }
        }
        RowLayout {
            Repeater {
                model: ["Su","Mo","Tu","We","Th","Fr","Sa"]
                ClockButton {
                    required property int index
                    required property string modelData
                    caption: modelData
                    selected: !!(panel.days & (1<<index))
                    onClicked: panel.days ^= 1<<index
                }
            }
            Text { text: panel.days ? "Repeat" : "Once"; color: Theme.muted }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 25
            color: Theme.surface
            radius: 8
            TextInput {
                id: label
                Keys.onEscapePressed: panel.editing = -2
                anchors.fill: parent
                anchors.leftMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                maximumLength: 40
                clip: true
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !label.text; text: "Alarm label"; color: Theme.muted }
            }
        }
    }
}
