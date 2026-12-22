import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

Chip {
    required property var panel
    id: cpuChip
    PopupMark { active: cpuPopup.showing }
    visible: Prefs.shown("CPU")
    text: "  " + SystemStats.cpu + (SystemStats.gameModeActive ? "   Gamemode active" : "")
    color: SystemStats.gameModeActive ? Theme.gameBackground : "transparent"
    ink: SystemStats.gameModeActive ? Theme.gameText : Prefs.ink("CPU")
    actionable: false

    BarPopup {
        id: cpuPopup
        panel: cpuChip.panel
        trigger: cpuChip
        implicitWidth: 416
        implicitHeight: Math.min(panel.screen.height - panel.height - 12, cpuContent.implicitHeight + 34)
        centered: true
        property var activity: []
        property var temps: []
        function temperature(value) { return Number(value) > 0 ? Math.round(value/1000) + " °C" : "—" }
        Process {
            running: cpuPopup.visible
            command: ["bash", Quickshell.shellPath("scripts/sensors.sh")]
            stdout: SplitParser { onRead: data => cpuPopup.temps = data.split("\t") }
        }
        Process {
            running: cpuPopup.visible
            command: ["gawk", "-f", Quickshell.shellPath("scripts/activity.awk")]
            stdout: SplitParser { onRead: data => cpuPopup.activity = data.split("\t") }
        }
        onVisibleChanged: activity = []

        DrawerScroll {
            drawer: cpuPopup
            bodyHeight: cpuContent.implicitHeight
            Column {
                id: cpuContent
                width: parent.width
                spacing: 6
                Text {
                    text: "CPU usage  ·  " + SystemStats.cpu.split(" ").pop() + "  ·  " + cpuPopup.temperature(cpuPopup.temps[0])
                    color: Theme.foreground
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                HistoryGraph {
                    width: parent.width
                    samples: cpuPopup.visible ? SystemStats.cpuHistory : []
                    series: [{ key: "usage", color: Theme.colors.accent }]
                    peak: 100
                    formatTick: n => n + "%"
                }

                Text {
                    text: "GPU usage  ·  " + (SystemStats.gpuUsage >= 0 ? SystemStats.gpuUsage + "%" : "Unavailable") + "  ·  " + cpuPopup.temperature(cpuPopup.temps[1])
                    color: Theme.foreground
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                HistoryGraph {
                    width: parent.width
                    visible: SystemStats.gpuUsage >= 0
                    samples: cpuPopup.visible ? SystemStats.gpuHistory : []
                    series: [{ key: "usage", color: Theme.colors.accent }]
                    peak: 100
                    formatTick: n => n + "%"
                }
                Column {
                    id: memory
                    width: parent.width
                    spacing: 5
                    readonly property bool valid: SystemStats.ramTotal > 0 && SystemStats.ramAvailable >= 0 && SystemStats.ramAvailable <= SystemStats.ramTotal
                    readonly property real used: SystemStats.ramTotal - SystemStats.ramAvailable
                    readonly property real fraction: valid ? used / SystemStats.ramTotal : 0
                    Item {
                        width: parent.width
                        height: 18
                        Text {
                            text: "Memory"
                            color: Theme.foreground
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        Text {
                            anchors.right: parent.right
                            color: Theme.foreground
                            font.pixelSize: 13
                            text: memory.valid ? (memory.used / 1048576).toFixed(1) + " / "
                                + (SystemStats.ramTotal / 1048576).toFixed(1) + " GiB  ·  "
                                + Math.round(memory.fraction * 100) + "%" : "Unavailable"
                        }
                    }
                    Rectangle {
                        width: parent.width
                        height: 5
                        radius: 3
                        color: "#40000000"
                        Rectangle {
                            width: parent.width * memory.fraction
                            height: parent.height
                            radius: 3
                            color: memory.fraction >= 0.9 ? Theme.colors.warning : Theme.colors.accent
                        }
                    }
                }
                Column {
                    id: gameStats
                    visible: SystemStats.gameModeActive
                    width: parent.width
                    spacing: 4
                    property var fields: []
                    Process {
                        running: cpuPopup.visible && SystemStats.gameModeActive
                        command: ["bash", Quickshell.shellPath("scripts/status.sh"), "gaming"]
                        stdout: SplitParser { onRead: line => gameStats.fields = line.split("\t") }
                        onExited: gameStats.fields = []
                    }
                    Text {
                        text: "GameMode" + (gameStats.fields[2] ? "  ·  " + gameStats.fields[2] : "")
                        color: Theme.gameText
                        font.weight: Font.DemiBold
                        padding: 4
                        Rectangle { z: -1; anchors.fill: parent; radius: 5; color: Theme.gameBackground }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: gameStats.fields[1] || (gameStats.fields.length ? "Client names unavailable" : "Checking registered clients…")
                        color: Theme.foreground
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: gameStats.fields[0] || ""
                        color: Theme.secondary
                        font.pixelSize: 12
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.divider }
                Text {
                    text: "Top processes  ·  CPU (2 s)"
                    color: Theme.secondary
                    font.pixelSize: 12
                }
                Repeater {
                    model: 3
                    Item {
                        required property int index
                        width: cpuContent.width
                        height: 16
                        Text {
                            width: parent.width - 54
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            color: Theme.foreground
                            font.pixelSize: 13
                            text: cpuPopup.activity[index * 2] || (index ? "" : cpuPopup.activity.length ? "Idle" : "Sampling…")
                        }
                        Text {
                            anchors.right: parent.right
                            color: Theme.foreground
                            font.pixelSize: 13
                            text: cpuPopup.activity[index * 2 + 1] ? cpuPopup.activity[index * 2 + 1] + "%" : ""
                        }
                    }
                }
                StorageView { width: cpuContent.width; active: cpuPopup.visible }
                Chip {
                    width: parent.width
                    text: "Open Task Manager OG"
                    command: ["tmog"]
                    onClicked: cpuPopup.dismiss()
                }
            }
        }
    }
}
