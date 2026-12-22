import QtQuick
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: power
    required property bool active
    property string pending: ""
    property string error: ""
    readonly property var actions: [
        {label: "Screens off", command: ["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "disable" })']},
        {label: "Sleep", command: ["systemctl", "suspend"]},
        {label: "Restart", command: ["systemctl", "reboot"]},
        {label: "Shut down", command: ["systemctl", "poweroff"]}
    ]
    spacing: 7
    onActiveChanged: { pending = ""; error = "" }
    onPendingChanged: if (pending) guard.restart()
    Timer { id: guard; interval: 500 }
    Process {
        id: request
        onExited: code => { if (code !== 0) power.error = "Power action unavailable" }
    }
    function confirm() {
        const action = actions.find(a => a.label === pending)
        if (!action || guard.running || request.running || !active) return
        pending = ""
        request.command = action.command
        request.running = true
    }
    component Option: Chip {
        actionable: true
        enabled: !request.running
        color: hovered ? "#35ffffff" : "#18ffffff"
        ink: Theme.foreground
    }
    Text {
        text: power.pending ? power.pending + " now?" : power.error || "Power"
        color: power.error ? Theme.colors.danger : Theme.foreground
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }
    Grid {
        columns: 2
        visible: !power.pending
        spacing: 6
        Repeater {
            model: power.actions
            Option {
                required property var modelData
                text: modelData.label
                width: (power.width - 6) / 2
                onClicked: { power.error = ""; power.pending = text }
            }
        }
    }
    Row {
        visible: !!power.pending
        spacing: 6
        Option { width: (power.width - 6)/2; text: "Cancel"; onClicked: power.pending = "" }
        Option {
            width: (power.width - 6)/2
            ink: Theme.colors.danger
            enabled: !guard.running && !request.running
            opacity: enabled ? 1 : 0.5
            text: "Confirm " + power.pending
            onClicked: power.confirm()
        }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.divider }
}
