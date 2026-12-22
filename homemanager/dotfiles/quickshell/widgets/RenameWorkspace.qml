import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

FadingPanel {
    id: dialog
    property int number: 0
    implicitWidth: 320
    implicitHeight: 140
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    function edit(ws) {
        number = ws.id
        field.text = Prefs.data.names[number] || (ws.name === String(number) ? "" : ws.name)
        showing = true
        field.forceActiveFocus()
        field.selectAll()
    }
    function save() {
        const name = field.text.trim()
        if (/[\x00-\x1f]/.test(name)) return
        Prefs.update("names",String(number),name)
        Quickshell.execDetached(["hyprctl","dispatch","hl.dsp.workspace.rename({workspace="+number+",name="+JSON.stringify(name || String(number))+"})"])
        showing = false
    }
    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Theme.controls.background
        Keys.onEscapePressed: dialog.showing=false
        Column {
            anchors.centerIn: parent
            spacing: 9
            Text { text: "Rename workspace " + dialog.number; color: Theme.controls.text }
            PanelField {
                id: field
                width: 280
                maximumLength: 32
                placeholderText: "Number only"
                onAccepted: dialog.save()
            }
            Row {
                spacing: 8
                SettingsButton { text: "Cancel"; onClicked: dialog.showing=false }
                SettingsButton { text: "Save"; onClicked: dialog.save() }
            }
        }
    }
}
