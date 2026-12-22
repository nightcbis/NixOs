import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: view
    required property bool active
    property var monitors: []
    property string error: ""
    readonly property bool testing: apply.running
    property int seconds: 0
    spacing: 9
    onActiveChanged: {
        if (active && !testing) query.running = true
        else if (seconds) finish(false)
    }
    function command(m, mode, scale) {
        if (!/^[\w.-]+$/.test(m.name) || !/^\d+x\d+@[0-9.]+$/.test(mode) || !(Number(scale)>0)) return ""
        return 'hl.monitor({output="'+m.name+'", mode="'+mode+'", position="'+Number(m.x)+'x'+Number(m.y)+'", scale='+Number(scale)+', transform='+Number(m.transform)+'})'
    }
    function finish(keep) {
        if (!seconds || !testing) return
        seconds = 0
        apply.write(keep ? "keep\n" : "revert\n")
    }
    Process {
        id: query
        command: ["hyprctl","-j","monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { view.monitors = JSON.parse(text) } catch(e) { view.error="Unable to read displays" }
            }
        }
    }
    Process {
        id: apply
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (line !== "testing") return
                view.seconds = 15
                if (!view.active) view.finish(false)
            }
        }
        onExited: code => {
            view.seconds = 0
            if (code === 3) view.error = "Could not restore the previous display mode."
            else if (code !== 0) view.error = "Could not start or apply the display test."
            if (view.active) query.running = true
        }
    }
    // Informational only. The independent service enforces the deadline.
    Timer { running: view.seconds > 0; repeat: true; interval: 1000; onTriggered: --view.seconds }
    Text { text: "Displays"; color: Theme.controls.text; font.pixelSize: 17; font.weight: Font.DemiBold }
    Text { width: parent.width; wrapMode: Text.Wrap; color: Theme.controls.hint; text: "Bar placement is saved. Display mode and scale apply to this session only." }
    Text { visible: !!view.error; text: view.error; color: Theme.controls.error }
    Row {
        visible: view.seconds > 0
        spacing: 6
        SettingsButton { text: "Keep display mode"; onClicked: view.finish(true) }
        SettingsButton { text: "Revert (" + view.seconds + ")"; onClicked: view.finish(false) }
    }
    Repeater {
        model: view.monitors
        Column {
            id: output
            required property var modelData
            readonly property var m: modelData
            readonly property var modes: m.availableModes.map(v => v.replace(/Hz$/,""))
            width: view.width
            spacing: 6
            Text { text: output.m.name + "  ·  " + output.m.model; color: Theme.controls.text; width: parent.width; elide: Text.ElideRight }
            Row {
                spacing: 6
                PanelComboBox {
                    id: resolution
                    width: 205
                    model: output.modes
                    currentIndex: Math.max(0,output.modes.findIndex(v=>v.startsWith(output.m.width+"x"+output.m.height+"@") && Math.abs(Number(v.split("@")[1])-output.m.refreshRate)<0.1))
                }
                PanelComboBox {
                    id: scale
                    width: 120
                    model: [...new Set([output.m.scale,1,1.25,1.5,1.75,2])]
                }
            }
            Row {
                spacing: 6
                SettingsButton {
                    text: "Test mode"
                    enabled: !view.testing && !query.running && !!resolution.currentText
                    onClicked: {
                        const m = output.m
                        const next = view.command(m,resolution.currentText,scale.currentText)
                        const original = view.command(m,m.width+"x"+m.height+"@"+m.refreshRate,m.scale)
                        if (!next || !original) { view.error="Unsupported display mode"; return }
                        view.error = ""
                        apply.command = ["bash", Quickshell.shellPath("scripts/display-test.sh"), original, next]
                        apply.running = true
                    }
                }
                SettingsButton {
                    readonly property bool shown: Prefs.outputs.includes(output.m.name)
                    text: shown ? "Hide bar" : "Show bar"
                    enabled: !view.testing && (!shown || Prefs.outputs.length>1)
                    onClicked: {
                        view.closeSettings()
                        Prefs.setOutput(output.m.name, !shown)
                    }
                }
            }
        }
    }
    signal closeSettings()
}
