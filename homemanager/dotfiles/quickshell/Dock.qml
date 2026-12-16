import QtQuick
import Quickshell

PanelWindow {
    id: dock
    required property var modelData
    screen: modelData
    anchors.bottom: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: apps.implicitWidth + 16
    implicitHeight: 65
    property bool revealed: true

    // Only the bottom two pixels intercept input while the dock is hidden.
    mask: Region {
        x: 0
        y: dock.revealed ? 0 : dock.height - 2
        width: dock.width
        height: dock.revealed ? dock.height : 2
    }

    Timer {
        interval: 5000
        running: dock.revealed && !hover.hovered
        onTriggered: dock.revealed = false
    }

    Item {
        anchors.fill: parent
        HoverHandler {
            id: hover
            onHoveredChanged: if (hovered) dock.revealed = true
        }

        PanelSurface {
            anchors.bottomMargin: 5
            opacity: dock.revealed ? 1 : 0
            transform: Translate {
                y: dock.revealed ? 0 : dock.height
                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Row {
                id: apps
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: [
                        { name: "Hyprlauncher", command: ["hyprlauncher"] },
                        { name: "Zen Browser", command: ["zen-twilight", "--name", "zen-twilight"], icon: "icons/hicolor/128x128/apps/zen-twilight.png" },
                        { name: "ChatGPT", command: ["chatgpt"], icon: "pixmaps/chatgpt.png" },
                        { name: "Bitwarden", command: ["bitwarden"], icon: "icons/hicolor/128x128/apps/bitwarden.png" }
                    ]
                    Rectangle {
                        id: button
                        required property var modelData
                        width: 48
                        height: 48
                        radius: 10
                        color: pointer.containsMouse ? "#20ffffff" : "transparent"
                        scale: pointer.pressed ? 0.94 : pointer.containsMouse ? 1.08 : 1
                        Behavior on scale { NumberAnimation { duration: 110 } }
                        Accessible.name: modelData.name
                        Accessible.role: Accessible.Button

                        Grid {
                            visible: !button.modelData.icon
                            anchors.centerIn: parent
                            columns: 3
                            spacing: 4
                            Repeater {
                                model: 9
                                Rectangle { width: 6; height: 6; radius: 2; color: "#e4edf2" }
                            }
                        }
                        Image {
                            anchors.centerIn: parent
                            width: 36
                            height: 36
                            sourceSize.width: 96
                            fillMode: Image.PreserveAspectFit
                            source: button.modelData.icon ? "file:///run/current-system/sw/share/" + button.modelData.icon : ""
                        }
                        MouseArea {
                            id: pointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(button.modelData.command)
                        }
                    }
                }
            }
        }
    }
}
