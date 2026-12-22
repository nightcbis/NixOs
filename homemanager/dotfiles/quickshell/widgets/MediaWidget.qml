import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.components
import qs.services

PanelIcon {
    required property var panel
    id: media
    visible: Prefs.shown("Media") && !!MediaState.player
    ink: Prefs.ink("Media")
    hint: MediaState.player?.isPlaying ? "Pause" : "Play"
    readonly property string symbol: MediaState.player?.isPlaying ? "󰏤" : "󰐊"
    width: wave.implicitWidth + 12
    Row {
        id: wave
        x: 6
        height: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: 7
            Rectangle {
                required property int index
                width: 3
                height: MediaState.meterEnabled ? 3 + Math.round(16 * MediaState.samples[index]) : 3
                anchors.verticalCenter: parent.verticalCenter
                radius: 1.5
                color: media.ink
                opacity: 0.55 + index * 0.075
                Behavior on height { NumberAnimation { duration: 65; easing.type: Easing.OutQuad } }
            }
        }
    }
    actionable: !!MediaState.player?.canTogglePlaying
    onClicked: if (actionable) MediaState.player.togglePlaying()
    PopupMark { active: mediaPopup.showing }

    BarPopup {
        id: mediaPopup
        panel: media.panel
        trigger: media
        implicitWidth: 430
        implicitHeight: 180
        centered: true
        reveal: false

        ClippingRectangle {
            id: cover
            x: 40; y: 16
            width: 96; height: 96; radius: 10
            color: "#24000000"
            Text {
                anchors.centerIn: parent
                text: "♫"
                font.pixelSize: 32
                color: Theme.secondary
                visible: artwork.status !== Image.Ready
            }
            Image {
                id: artwork
                anchors.fill: parent
                asynchronous: true
                sourceSize: Qt.size(240, 240)
                fillMode: Image.PreserveAspectCrop
                source: mediaPopup.visible ? (MediaState.player?.trackArtUrl || "") : ""
            }
        }
        Column {
            x: cover.x + cover.width + 14
            width: mediaPopup.width - x - 40
            y: cover.y + (cover.height - implicitHeight) / 2
            spacing: 4
            Text {
                width: parent.width
                text: (MediaState.player?.identity || "Media") + (MediaState.player?.isPlaying ? "  ·  Playing" : MediaState.player?.playbackState === MprisPlaybackState.Paused ? "  ·  Paused" : "  ·  Stopped")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.secondary
                font.pixelSize: 12
            }
            Text {
                width: parent.width
                text: MediaState.player?.trackTitle || "Unknown title"
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Theme.foreground
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                text: MediaState.player?.trackArtist || MediaState.player?.trackAlbum || ""
                visible: !!text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.secondary
                font.pixelSize: 13
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 124
            spacing: 10
            component Transport: PanelIcon {
                width: 54; height: 38
                radius: 12
                actionable: true
                color: hovered ? "#38ffffff" : "#16ffffff"
            }
            Transport {
                hint: "Previous"
                text: "󰒮"
                enabled: !!MediaState.player?.canGoPrevious
                onClicked: MediaState.player?.previous()
            }
            Transport {
                hint: media.hint
                text: media.symbol
                enabled: media.actionable
                color: hovered ? Theme.mix(Theme.colors.focus, Theme.colors.text, 0.35) : Theme.colors.focus
                ink: Theme.readable(Theme.colors.focusText, color.toString())
                onClicked: MediaState.player?.togglePlaying()
            }
            Transport {
                hint: "Next"
                text: "󰒭"
                enabled: !!MediaState.player?.canGoNext
                onClicked: MediaState.player?.next()
            }
        }
    }
}
