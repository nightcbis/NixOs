pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property bool switching: switchOutput.running
    readonly property bool failed: switchOutput.failed
    // Track capture links, excluding desktop audio monitors and playback.
    readonly property var captureLinks: Pipewire.links.values.filter(l =>
        l.source?.audio && !l.source.isSink && !l.source.isStream && l.target?.isStream)
    readonly property var recordings: captureLinks.filter(l => l.state === PwLinkState.Active)
    readonly property var microphones: [...new Set(recordings.map(l => l.source))]
    readonly property var recorders: [...new Set(recordings.map(l => l.target))]
    PwObjectTracker { objects: root.captureLinks }
    PwObjectTracker { objects: root.microphones.concat(root.recorders) }
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    readonly property var audioOutputs: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream && n.name !== "auto_null")
    function outputLabel(node) {
        if (node.name.includes("CORSAIR_HS70")) return "Corsair HS70 Pro"
        if (node.name === "alsa_output.pci-0000_0c_00.4.analog-stereo") return "Speakers"
        return node.description || node.nickname || node.name
    }
    function selectOutput(node) {
        if (!node || switchOutput.running) return
        switchOutput.failed = false
        switchOutput.command = ["switch-audio-output", node.name]
        switchOutput.running = true
    }
    Process {
        id: switchOutput
        property bool failed: false
        onExited: (code, status) => failed = code !== 0 || status !== 0
    }
}
