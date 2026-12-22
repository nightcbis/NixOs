import QtQuick
import qs.components
import qs.services

Chip {
    required property var panel
    id: volumeChip
    PopupMark { active: audioPopup.showing }
    visible: Prefs.shown("Volume")
    ink: Prefs.ink("Volume")
    horizontalPadding: 5
    readonly property var audio: AudioState.sink?.audio
    readonly property bool headset: /headset|headphone|hs70/i.test(AudioState.sink?.description ?? "")
    actionable: true
    audioControls: true
    Accessible.name: "Toggle mute"
    onClicked: if (audio) audio.muted = !audio.muted
    onVolumeStep: delta => {
        if (audio) audio.volume = Math.max(0, Math.min(1, audio.volume + delta * 0.05))
    }
    width: !audio || audio.muted ? Prefs.iconWidth : implicitWidth
    text: !audio || audio.muted ? "" : (headset ? "  " : "  ") + Math.round(audio.volume * 100) + "%"

    BarPopup {
        id: audioPopup
        panel: volumeChip.panel
        trigger: volumeChip
        implicitWidth: 360
        implicitHeight: content.implicitHeight + 34

        Item {
            x: 40; y: 16
            width: 280
            height: Math.max(0, audioPopup.revealedHeight - 28)
            clip: true
            Column {
                id: content
                width: parent.width
                spacing: 6
                Text {
                    text: "Audio output"
                    color: Theme.foreground
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: AudioState.audioOutputs
                    Chip {
                        required property var modelData
                        width: content.width
                        height: 34
                        selected: AudioState.sink?.name === modelData.name
                        text: (selected ? "✓  " : "") + AudioState.outputLabel(modelData)
                        actionable: true
                        enabled: !AudioState.switching
                        onClicked: AudioState.selectOutput(modelData)
                    }
                }
                Text {
                    visible: !AudioState.audioOutputs.length || AudioState.failed
                    text: AudioState.audioOutputs.length ? "Could not switch all audio streams" : "No audio outputs connected"
                    color: Theme.colors.warning
                }
                Row {
                    spacing: 8
                    Chip {
                        width: 32
                        actionable: true
                        enabled: !!volumeChip.audio
                        text: volumeChip.audio?.muted ? "" : ""
                        Accessible.name: "Toggle mute"
                        onClicked: volumeChip.clicked()
                    }
                    PanelSlider {
                        accent: Theme.colors.accent
                        width: 182; height: 28
                        enabled: !!volumeChip.audio
                        value: volumeChip.audio?.volume ?? 0
                        Accessible.name: "Volume"
                        onMoved: if (volumeChip.audio) volumeChip.audio.volume = value
                    }
                    Text {
                        height: 28
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.foreground
                        text: Math.round((volumeChip.audio?.volume ?? 0) * 100) + "%"
                    }
                }
                Chip {
                    width: content.width
                    text: "Advanced audio settings"
                    command: ["pavucontrol"]
                }
            }
        }
    }
}
