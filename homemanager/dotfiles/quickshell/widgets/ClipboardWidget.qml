import QtQuick
import qs.components
import qs.services

PanelIcon {
    required property var panel
    id: clipboardChip
    PopupMark { active: clipboardPopup.showing }
    visible: Prefs.shown("Clipboard")
    ink: Prefs.ink("Clipboard")
    text: ""
    hint: "Clipboard history"
    actionable: false

    BarPopup {
        id: clipboardPopup
        panel: clipboardChip.panel
        trigger: clipboardChip
        implicitWidth: 374
        implicitHeight: clips.implicitHeight + 32

        Item {
            x: 40; y: 16
            width: clipboardPopup.width - 80
            height: Math.max(0, clipboardPopup.revealedHeight - 28)
            clip: true
            ClipboardView {
                id: clips
                width: parent.width
                active: clipboardPopup.visible
                onCloseRequested: clipboardPopup.dismiss()
            }
        }
    }
}
