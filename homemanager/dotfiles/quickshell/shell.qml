import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

ShellRoot {
    id: root
    property string cpu
    property var status: ["Disconnected", "Off", "", ""]
    property string calendar
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0]
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    SystemClock { id: clock; precision: SystemClock.Seconds }

    Process {
        running: true
        command: ["gawk", "-f", Quickshell.shellPath("cpu.awk")]
        stdout: SplitParser { onRead: data => root.cpu = data }
    }
    Process {
        running: true
        command: ["bash", Quickshell.shellPath("status.sh")]
        stdout: SplitParser { onRead: data => root.status = data.split("\t") }
    }
    Process {
        id: month
        running: true
        command: ["cal", "-m", "-w", "--color=never"]
        stdout: StdioCollector { onStreamFinished: root.calendar = text.replace(/\s+$/, "") }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: month.running = true }

    readonly property var outputs: Quickshell.screens.filter(s => ["DP-1", "eDP-1"].includes(s.name))

    Variants {
        model: root.outputs
        Dock {}
    }

    Variants {
        model: root.outputs
        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            margins { top: 5; left: 5; right: 5 }
            implicitHeight: 36
            color: "transparent"

            PanelSurface {}

            Row {
                id: left
                x: 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: Hyprland.workspaces
                    Chip {
                        required property var modelData
                        visible: modelData.id > 0
                        text: modelData.name && modelData.name !== String(modelData.id)
                            ? modelData.id + " - " + modelData.name
                            : String(modelData.id)
                        actionable: true
                        selected: modelData.active
                        onClicked: modelData.activate()
                    }
                }
                Chip { text: "  " + root.cpu; command: ["tmog"] }
            }

            Chip {
                id: music
                x: left.x + left.width + left.spacing
                anchors.verticalCenter: parent.verticalCenter
                text: "  " + [root.player?.trackArtist, root.player?.trackTitle].filter(Boolean).join(" - ")
                width: Math.min(implicitWidth, panel.width * 0.19, Math.max(0, right.x - x - 13))
                visible: !!root.player && width > 30
                actionable: true
                onClicked: root.player?.togglePlaying()
            }

            Chip {
                anchors.centerIn: parent
                text: Hyprland.activeToplevel?.title ?? ""
                width: Math.min(implicitWidth, Math.max(0, panel.width - 2 * Math.max(music.visible ? music.x + music.width : left.x + left.width, right.width + right.anchors.rightMargin) - 22))
                visible: text.length > 0 && width > 40
            }

            Row {
                id: right
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Repeater {
                    model: SystemTray.items
                    Item {
                        id: tray
                        required property var modelData
                        width: 23
                        height: 28
                        IconImage { anchors.centerIn: parent; implicitSize: 18; source: tray.modelData.icon }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: event => {
                                if (event.button === Qt.MiddleButton) tray.modelData.secondaryActivate()
                                else if (event.button === Qt.RightButton || tray.modelData.onlyMenu)
                                    tray.modelData.display(panel, tray.mapToItem(panel.contentItem, 0, 0).x, panel.height)
                                else tray.modelData.activate()
                            }
                        }
                    }
                }
                Chip {
                    text: hint === "Off" ? "󰂲" : hint === "On" ? "󰂯" : "󰂱"
                    hint: root.status[1]
                    command: ["blueman-manager"]
                }
                Chip { text: ""; hint: "Clipboard"; command: ["nwg-clipman"] }
                Chip {
                    hint: root.status[0]
                    text: hint.startsWith("wifi") ? "󰤢" : hint.startsWith("ethernet") ? "󰈀" : "󰤠"
                    command: ["nm-connection-editor"]
                }
                Chip {
                    readonly property var audio: root.sink?.audio
                    text: !audio || audio.muted ? "" : "  " + Math.round(audio.volume * 100) + "%"
                    command: ["pavucontrol"]
                }
                Chip {
                    visible: !!root.status[2]
                    readonly property int level: Number(root.status[2])
                    text: (root.status[3] === "Charging" ? "" : "") + "  " + level + "%"
                    hint: root.status[3]
                    ink: level <= 15 ? "#ff8899" : level <= 30 ? "#ffcc66" : "#eeeeee"
                }
                Chip {
                    actionable: true
                    id: clockChip
                    ink: "#ffffff"
                    property bool showDate: false
                    text: Qt.formatDateTime(clock.date, showDate ? "yyyy-MM-dd HH:mm:ss" : "dddd HH:mm:ss")
                    onClicked: showDate = !showDate

                    PopupWindow {
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 5
                        anchor.rect.y: panel.height + 5
                        visible: clockChip.hovered && root.calendar.length > 0
                        implicitWidth: calendarText.implicitWidth + 32
                        implicitHeight: calendarText.implicitHeight + 24
                        color: "transparent"

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: "#fa142632"
                            border.color: "#24d3faff"
                            Text {
                                id: calendarText
                                anchors.centerIn: parent
                                text: root.calendar
                                textFormat: Text.PlainText
                                color: "#ffffff"
                                font.family: "monospace"
                                font.pixelSize: 14
                                lineHeight: 1.25
                            }
                        }
                    }
                }
            }
        }
    }
}
