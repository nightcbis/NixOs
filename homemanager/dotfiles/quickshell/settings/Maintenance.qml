import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: view
    required property bool active
    property var fields: []
    readonly property bool busy: ["activating", "active", "deactivating"].includes(fields[5])
    readonly property real fraction: Number(fields[1]) > 0 ? Number(fields[0])/Number(fields[1]) : 0
    property bool confirming: false
    spacing: 6
    onActiveChanged: confirming = false
    function gib(bytes) { return Math.round(Number(bytes)/1073741824) }
    Process {
        id: sample
        command: ["bash", Quickshell.shellPath("scripts/maintenance.sh")]
        stdout: SplitParser { onRead: line => view.fields = line.split("\t") }
    }
    Timer {
        running: view.active
        triggeredOnStart: true
        repeat: true
        interval: view.busy ? 2000 : 10000
        onTriggered: if (!sample.running) sample.running = true
    }
    component Label: Text {
        color: Theme.foreground
        font.pixelSize: 13
    }
    component Detail: Row {
        required property string title
        required property string value
        width: view.width
        Label { width: 130; color: Theme.secondary; text: parent.title }
        Label { width: view.width - 130; horizontalAlignment: Text.AlignRight; text: parent.value }
    }
    Label { text: "System maintenance"; font.pixelSize: 15; font.weight: Font.DemiBold }
    Detail {
        title: "Nix store disk"
        value: view.fields[1] ? view.gib(view.fields[0]) + " / " + view.gib(view.fields[1]) + " GiB   ·   " + Math.round(view.fraction*100) + "%" : "Reading…"
    }
    Rectangle {
        width: parent.width; height: 5; radius: 3
        color: "#40000000"
        Rectangle {
            width: parent.width * view.fraction; height: parent.height; radius: 3
            color: view.fraction > 0.9 ? Theme.colors.warning : Theme.colors.accent
        }
    }
    Detail { title: "NixOS generations"; value: view.fields[2] || "—" }
    Detail { title: "User generations"; value: view.fields[6] || "—" }
    Detail { title: "Home Manager"; value: view.fields[7] || "—" }
    Detail { title: "Last cleanup"; value: view.fields[3] || "—" }
    Detail { title: "Next cleanup"; value: view.fields[4] || "—" }
    Label {
        visible: view.confirming || view.fields[5] === "failed"
        width: parent.width
        wrapMode: Text.Wrap
        text: view.confirming ? "Keep five generations each for NixOS, your user profile and Home Manager, then clean the store?"
            : "Last attempt failed. Check the nix-gc journal."
        color: Theme.colors.warning
    }
    component Action: Chip {
        actionable: true
        color: hovered ? Theme.controls.hover : Theme.controls.button
        ink: Theme.controls.text
    }
    Action {
        width: parent.width
        visible: !view.confirming
        enabled: !view.busy && !!view.fields[5]
        text: view.busy ? "Cleaning up…" : "Clean up now"
        onClicked: view.confirming = true
    }
    Row {
        visible: view.confirming
        spacing: 6
        Action { width: (view.width - 6)/2; text: "Cancel"; onClicked: view.confirming = false }
        Action {
            width: (view.width - 6)/2
            text: "Confirm cleanup"
            enabled: !view.busy && !guard.running
            opacity: enabled ? 1 : 0.5
            Timer { id: guard; running: view.confirming; interval: 500 }
            onClicked: {
                view.confirming = false
                Quickshell.execDetached(["kitty", "--title", "NixOS cleanup", "-e", "bash", "-c",
                    "sudo systemctl start nix-gc.service || read -rp 'Cleanup failed. Press Enter to close.'"])
            }
        }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.divider }
}
