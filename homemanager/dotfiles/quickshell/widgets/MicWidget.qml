import QtQuick
import Quickshell
import qs.components
import qs.services

PanelIcon {
    required property var panel
    id: micChip
    PopupMark { active: micPopup.showing }
    visible: Prefs.shown("Microphone") && AudioState.microphones.length > 0
    readonly property bool muted: AudioState.microphones.every(n => n.audio.muted)
    text: muted ? "" : ""
    ink: muted ? Theme.secondary : Prefs.ink("Microphone", Theme.colors.danger)
    hint: muted ? "Unmute recording inputs" : "Mute recording inputs"
    actionable: true
    onClicked: {
        const mute = !muted
        for (const n of AudioState.microphones) n.audio.muted = mute
    }

    BarPopup {
        id: micPopup
        panel: micChip.panel
        trigger: micChip
        implicitWidth: 350
        implicitHeight: micInfo.implicitHeight + 32
        mask: Region {}
        reveal: false

        Column {
            id: micInfo
            x: 40; y: 16; width: 270
            spacing: 6
            Text {
                text: micChip.muted ? "Microphone muted" : "Microphone in use"
                color: micChip.ink
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            Repeater {
                model: AudioState.recorders
                Text {
                    required property var modelData
                    width: micInfo.width
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    text: modelData.properties?.["application.name"] || modelData.description || modelData.name
                    color: Theme.foreground
                }
            }
        }
    }
}
