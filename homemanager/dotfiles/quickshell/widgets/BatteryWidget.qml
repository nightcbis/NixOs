import QtQuick
import qs.components
import qs.services

Chip {
    required property var panel
    id: batteryChip
    PopupMark { active: batteryPopup.showing }
    horizontalPadding: 5
    visible: Prefs.shown("Battery") && !!SystemStats.status[0]
    readonly property int level: Number(SystemStats.status[0])
    text: (SystemStats.status[1] === "Charging" ? "" : "") + "  " + level + "%"
    ink: level <= 15 ? Theme.ink(Theme.colors.danger) : level <= 30 ? Theme.ink(Theme.colors.warning) : Prefs.ink("Battery")

    BarPopup {
        id: batteryPopup
        panel: batteryChip.panel
        trigger: batteryChip
        implicitWidth: 346
        implicitHeight: batteryContent.implicitHeight + 34

        Item {
            x: 40; y: 16
            width: 266
            height: Math.max(0, batteryPopup.revealedHeight - 28)
            clip: true
            Column {
                id: batteryContent
                width: parent.width
                spacing: 6
                Text {
                    width: parent.width
                    color: Theme.foreground
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    text: SystemStats.status[1] + "  ·  " + batteryChip.level + "%"
                }
                Rectangle {
                    width: parent.width
                    height: 5
                    radius: 3
                    color: "#40000000"
                    Rectangle {
                        width: parent.width * batteryChip.level / 100
                        height: parent.height
                        radius: 3
                        color: batteryChip.level <= 30 ? batteryChip.ink : Theme.colors.accent
                    }
                }
                Text {
                    color: Theme.foreground
                    font.pixelSize: 13
                    text: {
                        const state = SystemStats.status[1]
                        const m = Number(SystemStats.status[2])

                        if (state === "Full") return "Charge complete"
                        if (state !== "Charging" && state !== "Discharging") return "No active charge or drain"
                        const time = (m >= 60 ? Math.floor(m / 60) + "h " : "") + m % 60 + "m"
                        return (m > 0 ? "≈ " + time + (state === "Charging" ? " to full" : " left") : "Estimating time…")

                    }
                }
                BatteryDetails { width: parent.width; stats: SystemStats.status; history: SystemStats.powerHistory }
            }
        }
    }
}
