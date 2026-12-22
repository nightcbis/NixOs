pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property bool meterEnabled: mediaMeter.enabled
    readonly property var samples: levels.samples
    // Keep the same player available for Resume, even with multiple paused apps.
    readonly property var playing: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var lastPlaying: null
    onPlayingChanged: if (playing) lastPlaying = playing
    readonly property var player: playing ?? (lastPlaying?.playbackState === MprisPlaybackState.Paused
        ? lastPlaying : Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Paused) ?? Mpris.players.values.find(p => p === lastPlaying) ?? null)

    // Share one output monitor and a short peak history across all bars.
    PwNodePeakMonitor {
        id: mediaMeter
        node: AudioState.sink
        enabled: !!root.playing && !!AudioState.sink && Prefs.shown("Media")
        onEnabledChanged: if (!enabled) levels.reset()
        onNodeChanged: levels.reset()
    }
    Timer {
        id: levels
        property var samples: [0, 0, 0, 0, 0, 0, 0]
        function reset() { samples = [0, 0, 0, 0, 0, 0, 0] }
        interval: 65
        repeat: true
        running: mediaMeter.enabled
        onTriggered: {
            const peak = AudioState.sink?.audio?.muted ? 0 : mediaMeter.peak
            const level = Math.min(1, Math.sqrt(Math.max(0, peak || 0)))
            samples = samples.slice(1).concat([level])
        }
    }
}
