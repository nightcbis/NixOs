import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: view
    required property bool active
    signal closeRequested()
    property var entries: []
    property string message: ""
    spacing: 5

    // Reload after deletion so the next history item fills the vacant row.
    Process {
        id: removeEntry
        onExited: code => {
            if (code !== 0) {
                view.message = "Could not delete this item"
                return
            }
            view.entries = []
            if (view.active) history.running = true
        }
    }
    onActiveChanged: {
        confirmation.stop()
        entries = []
        message = ""
        if (active && !wipe.running) history.running = true
    }
    Process {
        id: history
        command: ["bash", "-c", "cliphist list | head -n 7"]
        stdout: SplitParser {
            onRead: line => {
                if (!view.active || !/^[0-9]+\t/.test(line)) return
                const tab = line.indexOf("\t")
                view.entries = view.entries.concat([{ key: line.slice(0, tab), preview: line.slice(tab+1) }])
            }
        }
    }
    Process {
        id: restore
        onExited: code => {
            if (code === 0) view.closeRequested()
            else view.message = "Could not restore this item"
        }
    }
    Text {
        text: "Clipboard history"
        font.pixelSize: 17
        font.weight: Font.DemiBold
        color: Theme.foreground
    }
    Text {
        visible: !!view.message || !view.entries.length
        text: view.message || (history.running ? "Loading…" : "No recent items")
        color: Theme.secondary
        font.pixelSize: 13
    }
    Repeater {
        model: view.entries
        Rectangle {
            required property var modelData
            width: view.width
            height: 32
            radius: 7
            color: hit.containsMouse ? "#28ffffff" : "#13000000"
            Text {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 36
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: modelData.preview
                font.pixelSize: 13
                color: Theme.foreground
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                anchors.rightMargin: 32
                hoverEnabled: true
                enabled: !wipe.running && !restore.running && !removeEntry.running
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    // Only pass the numeric ID. Keep binary data out of QML.
                    restore.command = ["bash", "-o", "pipefail", "-c",
                        "printf '%s\\t\\n' \"$1\" | cliphist decode | wl-copy", "restore", modelData.key]
                    restore.running = true
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                radius: 6
                color: removeHit.containsMouse ? "#30ff8899" : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: "Delete clipboard entry"
                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font.pixelSize: 17
                    color: removeHit.containsMouse ? Theme.ink(Theme.colors.danger) : Theme.secondary
                }
                MouseArea {
                    id: removeHit
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !wipe.running && !history.running && !restore.running && !removeEntry.running
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        view.message = ""
                        removeEntry.command = ["bash", "-o", "pipefail", "-c",
                            "printf '%s\\t\\n' \"$1\" | cliphist delete", "delete", modelData.key]
                        removeEntry.running = true
                    }
                }
            }
        }
    }
    Chip {
        width: parent.width
        text: "Search clipboard history"
        command: ["nwg-clipman"]
        onClicked: view.closeRequested()
    }
    Timer { id: confirmation; interval: 4000 }
    Process {
        id: wipe
        command: ["bash", "-c", "wl-copy --clear && cliphist wipe"]
        onExited: code => {
            view.entries = []
            view.message = code === 0 ? "Clipboard cleared" : "Could not clear the entire clipboard"
            if (view.active && code !== 0) history.running = true
        }
    }
    Chip {
        id: clearButton
        width: parent.width
        actionable: true
        enabled: !history.running && !removeEntry.running && !restore.running && !wipe.running
        text: wipe.running ? "Clearing…" : confirmation.running ? "Click again to clear everything" : "Clear clipboard"
        ink: confirmation.running || hovered ? Theme.ink(Theme.colors.danger) : Theme.foreground
        onClicked: {
            if (!confirmation.running) {
                confirmation.restart()
                return
            }
            confirmation.stop()
            view.message = ""
            wipe.running = true
        }
    }
}
