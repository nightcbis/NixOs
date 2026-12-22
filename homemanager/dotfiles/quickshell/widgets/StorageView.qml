import QtQuick
import Quickshell.Io
import qs.services

Column {
    id: view
    required property bool active
    property var disks: []
    spacing: 7

    Process {
        id: sample
        command: ["panel-storage"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { view.disks = JSON.parse(text) }
                catch (e) { view.disks = [] }
            }
        }
    }
    Timer {
        running: view.active
        triggeredOnStart: true
        repeat: true
        interval: 30000
        onTriggered: if (!sample.running) sample.running = true
    }

    Rectangle { width: view.width; height: 1; color: Theme.divider }
    Text {
        text: "Storage & disk health"
        color: Theme.foreground
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
    Text {
        visible: !view.disks.length
        text: sample.running ? "Reading drives…" : "No drive information"
        color: Theme.secondary
    }
    Repeater {
        model: view.disks
        Column {
            id: drive
            required property var modelData
            width: view.width
            spacing: 4
            Item {
                width: drive.width
                height: 18
                Text {
                    width: parent.width - health.width - 6
                    text: drive.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    color: Theme.foreground
                }
                Text {
                    id: health
                    anchors.right: parent.right
                    text: (drive.modelData.temp === null ? "" : drive.modelData.temp + "°C  ·  ")
                        + "SMART " + drive.modelData.status
                    font.pixelSize: 12
                    color: drive.modelData.status === "Warning" ? Theme.colors.danger
                         : drive.modelData.status === "OK" ? Theme.colors.accent : Theme.secondary
                }
            }
            Repeater {
                model: drive.modelData.volumes
                Column {
                    id: volume
                    required property var modelData
                    width: drive.width
                    spacing: 3
                    Item {
                        width: volume.width
                        height: 16
                        Text {
                            width: parent.width - space.width - 6
                            text: volume.modelData.mount === "/" ? "System" : volume.modelData.mount
                            textFormat: Text.PlainText
                            elide: Text.ElideMiddle
                            color: Theme.secondary
                            font.pixelSize: 12
                        }
                        Text {
                            id: space
                            anchors.right: parent.right
                            text: volume.modelData.free + " GiB free  ·  " + volume.modelData.used + "% used"
                            color: Theme.secondary
                            font.pixelSize: 12
                        }
                    }
                    Rectangle {
                        width: volume.width; height: 4; radius: 2; color: "#28ffffff"
                        Rectangle {
                            width: parent.width * Math.min(100, volume.modelData.used) / 100
                            height: 4; radius: 2
                            color: volume.modelData.used >= 95 ? Theme.colors.danger
                                 : volume.modelData.used >= 80 ? Theme.colors.warning : Theme.colors.focus
                        }
                    }
                }
            }
        }
    }
}
