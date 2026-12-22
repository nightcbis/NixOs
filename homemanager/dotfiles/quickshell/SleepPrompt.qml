import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.services

FadingPanel {
    id: prompt
    readonly property int timeoutSeconds: 15
    property int remaining: timeoutSeconds
    color: "#66000000"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay

    function ask() {
        if (visible || suspend.running) return
        remaining = timeoutSeconds
        showing = true
        guard.restart()
        dismiss.restart()
        card.forceActiveFocus()
    }
    function cancel() {
        showing = false
        dismiss.stop()
    }
    function confirm() {
        if (!showing || guard.running || suspend.running) return
        cancel()
        suspend.running = true
    }
    Timer { id: guard; interval: 600 }
    Timer {
        id: dismiss
        interval: 1000
        repeat: true
        onTriggered: {
            prompt.remaining--
            if (prompt.remaining <= 0) prompt.cancel()
        }
    }
    Process {
        id: suspend
        command: ["systemctl", "suspend"]
        onExited: code => {
            if (code !== 0) Quickshell.execDetached(["notify-send", "Sleep unavailable", "The computer stayed awake."])
        }
    }

    MouseArea { anchors.fill: parent; onClicked: prompt.cancel() }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 358
        height: 154
        radius: 14
        color: Theme.colors.center
        border.color: Theme.colors.edge
        Keys.onEscapePressed: prompt.cancel()
        Keys.onReturnPressed: prompt.cancel()
        Keys.onEnterPressed: prompt.cancel()
        MouseArea { anchors.fill: parent }
        Column {
            anchors.centerIn: parent
            spacing: 10
            Text {
                text: "Put this computer to sleep?"
                font.pixelSize: 19
                font.weight: Font.DemiBold
                color: Theme.readable(Theme.colors.text,Theme.colors.center)
            }
            Text {
                text: "Auto-cancel in " + prompt.remaining + (prompt.remaining === 1 ? " second" : " seconds")
                font.pixelSize: 13
                color: Theme.readable(Theme.colors.muted,Theme.colors.center)
            }
            Row {
                spacing: 10
                Chip {
                    width: 148; height: 36
                    text: "Stay awake"
                    actionable: true
                    color: Theme.colors.focus
                    ink: Theme.readable(Theme.colors.focusText,Theme.colors.focus)
                    border.width: hovered ? 1 : 0
                    border.color: "#80ececee"
                    onClicked: prompt.cancel()
                }
                Chip {
                    width: 148; height: 36
                    text: "Sleep"
                    actionable: true
                    enabled: !guard.running
                    opacity: enabled ? 1 : 0.5
                    color: hovered ? Theme.hover : Theme.colors.inactive
                    ink: Theme.readable(Theme.colors.text, color.toString())
                    border.width: hovered ? 1 : 0
                    border.color: "#80ececee"
                    onClicked: prompt.confirm()
                }
            }
        }
    }
}
