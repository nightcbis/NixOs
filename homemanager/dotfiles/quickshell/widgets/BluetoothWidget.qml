import QtQuick
import qs.components
import qs.services

PanelIcon {
    required property var panel
    id: bluetoothChip
    PopupMark { active: bluetoothPopup.showing }
    visible: Prefs.shown("Bluetooth")
    ink: Prefs.ink("Bluetooth")
    text: radios.connected ? "󰂱" : radios.powered ? "󰂯" : "󰂲"
    hint: "Bluetooth"
    actionable: false

    BarPopup {
        id: bluetoothPopup
        panel: bluetoothChip.panel
        trigger: bluetoothChip
        implicitWidth: 374
        implicitHeight: Math.min(panel.screen.height - panel.height - 12, radios.implicitHeight + 32)

        DrawerScroll {
            drawer: bluetoothPopup
            bodyHeight: radios.implicitHeight
            BluetoothView {
                id: radios
                width: parent.width
                onCloseRequested: bluetoothPopup.dismiss()
            }
        }
    }
}
