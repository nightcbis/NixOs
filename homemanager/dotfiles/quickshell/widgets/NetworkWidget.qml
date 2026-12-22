import QtQuick
import qs.components
import qs.services

PanelIcon {
    required property var panel
    hint: networkView.wired ? "ethernet" : networkView.current ? "wifi" : "disconnected"
    text: hint.startsWith("wifi") ? "󰤢" : hint.startsWith("ethernet") ? "󰈀" : "󰤠"
    id: networkChip
    PopupMark { active: networkPopup.showing }
    visible: Prefs.shown("Network")
    ink: Prefs.ink("Network")
    actionable: false

    PanelDrawer {
        id: networkPopup
        panel: networkChip.panel
        trigger: networkChip
        implicitWidth: 374
        implicitHeight: networkView.implicitHeight + 32
        property bool expanded: false
        sticky: expanded
        keyboard: expanded
        onShowingChanged: if (!showing) expanded = false

        Item {
            x: 40; y: 16
            width: networkPopup.width - 80
            height: Math.max(0, networkPopup.revealedHeight - 28)
            clip: true
            NetworkView {
                id: networkView
                width: parent.width
                active: networkPopup.visible
                expanded: networkPopup.expanded
                onManageRequested: networkPopup.expanded = true
                onCloseRequested: networkPopup.dismiss()
                Keys.onEscapePressed: networkPopup.dismiss()
            }
        }
    }
}
