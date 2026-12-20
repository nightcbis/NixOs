import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io

Column {
    id: view
    required property bool active
    property var monitors: []
    property string error: ""
    property string original: ""
    property int seconds: 0
    spacing: 9
    Component.onDestruction: if (original) revert()
    onActiveChanged: {
        if (active) query.running = true
        else if (seconds) revert()
    }
    function command(m, mode, scale) {
        if (!/^[\w.-]+$/.test(m.name) || !/^\d+x\d+@[0-9.]+$/.test(mode) || !(Number(scale)>0)) return ""
        return 'hl.monitor({output="'+m.name+'", mode="'+mode+'", position="'+Number(m.x)+'x'+Number(m.y)+'", scale='+Number(scale)+', transform='+Number(m.transform)+'})'
    }
    function revert() {
        seconds = 0
        if (original) Quickshell.execDetached(["hyprctl","eval",original])
        original = ""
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
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok") { view.error="Could not apply display mode"; view.revert() }
        }
    }
    Timer { running: view.seconds > 0; repeat: true; interval: 1000; onTriggered: if (--view.seconds <= 0) view.revert() }
    Text { text: "Displays"; color: "#ececee"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Text { width: parent.width; wrapMode: Text.Wrap; color: "#c5c6ca"; text: "Bar placement is saved. Display mode and scale apply to this session only." }
    Text { visible: !!view.error; text: view.error; color: "#ffacb7" }
    Row {
        enabled: !apply.running
        visible: view.seconds > 0
        spacing: 6
        SettingsButton { text: "Keep display mode"; enabled: !apply.running; onClicked: { view.seconds=0; view.original=""; query.running=true } }
        SettingsButton { text: "Revert (" + view.seconds + ")"; onClicked: view.revert() }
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
            Text { text: output.m.name + "  ·  " + output.m.model; color: "#ececee"; width: parent.width; elide: Text.ElideRight }
            Row {
                spacing: 6
                Controls.ComboBox {
                    id: resolution
                    width: 205
                    model: output.modes
                    currentIndex: Math.max(0,output.modes.findIndex(v=>v.startsWith(output.m.width+"x"+output.m.height+"@") && Math.abs(Number(v.split("@")[1])-output.m.refreshRate)<0.1))
                }
                Controls.ComboBox {
                    id: scale
                    width: 120
                    model: [...new Set([output.m.scale,1,1.25,1.5,1.75,2])]
                }
            }
            Row {
                spacing: 6
                SettingsButton {
                    text: "Test mode"
                    enabled: !view.seconds && !apply.running && !!resolution.currentText
                    onClicked: {
                        const m = output.m
                        const next = view.command(m,resolution.currentText,scale.currentText)
                        view.original = view.command(m,m.width+"x"+m.height+"@"+m.refreshRate,m.scale)
                        if (!next || !view.original) { view.error="Unsupported display mode"; return }
                        view.error=""
                        view.seconds=15
                        apply.command=["hyprctl","eval",next]
                        apply.running=true
                    }
                }
                SettingsButton {
                    readonly property bool shown: Prefs.outputs.includes(output.m.name)
                    text: shown ? "Hide bar" : "Show bar"
                    enabled: !view.seconds && (!shown || Prefs.outputs.length>1)
                    onClicked: {
                        view.closeSettings()
                        Prefs.set("screens",shown ? Prefs.outputs.filter(n=>n!==output.m.name) : Prefs.outputs.concat([output.m.name]))
                    }
                }
            }
        }
    }
    signal closeSettings()
}
