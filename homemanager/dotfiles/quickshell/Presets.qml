import QtQuick
import QtQuick.Controls as Controls
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

Column {
    id: view
    property string message: ""
    property bool folderReady: false
    readonly property string directory: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME")+"/.local/share")+"/quickshell/themes"
    readonly property var builtins: ({
        Original: Theme.defaults,
        Nord: Object.assign({},Theme.defaults,{edge:"#434c5e",middle:"#3b4252",center:"#2e3440",accent:"#88c0d0",focus:"#81a1c1",borderStart:"#88c0d0",borderEnd:"#b48ead"}),
        Mocha: Object.assign({},Theme.defaults,{edge:"#45475a",middle:"#313244",center:"#1e1e2e",text:"#cdd6f4",accent:"#cba6f7",focus:"#f5c2e7",borderStart:"#cba6f7",borderEnd:"#89b4fa"})
    })
    spacing: 8
    function use(values) {
        const keys = Object.keys(Theme.defaults)
        if (!values || !keys.every(k => typeof values[k] === "string" && /^#[0-9a-f]{6}$/i.test(values[k]))) {
            message = "Invalid palette. Expected RGB hex values."
            return
        }
        const next = {}
        for (const k of keys) next[k] = values[k]
        Theme.colors = next
        message = "Previewing palette. Apply to save to theme.nix."
    }
    Process {
        id: file
        property bool reading
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (code) { view.message = "Cannot read file or export already exists."; return }
            if (reading) {
                try { view.use(JSON.parse(output.text)) } catch(e) { view.message = "Invalid JSON palette." }
            } else view.message = "Exported to the themes folder."
        }
    }
    Text { text: "Theme presets"; color: "#ececee"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Row {
        spacing: 6
        Repeater {
            model: Object.keys(view.builtins)
            SettingsButton {
                required property string modelData
                width: (view.width-12)/3
                text: modelData
                onClicked: view.use(view.builtins[modelData])
            }
        }
    }
    Row {
        Repeater {
            model: Object.keys(Theme.defaults)
            Rectangle { required property string modelData; width: view.width/Object.keys(Theme.defaults).length; height: 24; color: Theme.colors[modelData] }
        }
    }
    Controls.TextField {
        id: name
        width: parent.width
        placeholderText: "New preset name"
        maximumLength: 40
        validator: RegularExpressionValidator { regularExpression: /[a-zA-Z0-9][a-zA-Z0-9 _-]{0,39}/ }
    }
    Row {
        spacing: 6
        SettingsButton {
            width: (view.width-6)/2; text: "Save preset"
            enabled: name.acceptableInput && !Object.prototype.hasOwnProperty.call(Prefs.presets,name.text)
            onClicked: { Prefs.preset(name.text,Theme.colors); view.message="Saved " + name.text }
        }
        SettingsButton {
            width: (view.width-6)/2; text: "Export JSON"
            enabled: name.acceptableInput && !file.running
            onClicked: {
                file.reading = false
                file.command = ["bash","-c","set -eC; mkdir -p \"$1\"; printf '%s\\n' \"$3\" > \"$1/$2.json\"","export",view.directory,name.text,JSON.stringify(Theme.colors,null,2)]
                file.running = true
            }
        }
    }
    Repeater {
        model: Object.keys(Prefs.presets)
        Row {
            required property string modelData
            spacing: 6
            SettingsButton { width: view.width - 92; text: modelData; onClicked: view.use(Prefs.presets[modelData]) }
            SettingsButton {
                width: 86; text: guard.running ? "Confirm" : "Delete"
                Timer { id: guard; interval: 3000 }
                onClicked: { if (guard.running) Prefs.preset(modelData,null); else guard.restart() }
            }
        }
    }
    SettingsButton {
        width: view.width; text: "Open themes folder"
        onClicked: Quickshell.execDetached(["bash","-c","mkdir -p \"$1\" && xdg-open \"$1\"","open",view.directory])
    }
    Process {
        running: view.visible && !view.folderReady
        command: ["mkdir","-p",view.directory]
        onExited: code => { if (!code) { view.folderReady = true; files.folder = "file://" + view.directory } }
    }
    FolderListModel {
        id: files
        showHidden: false
        nameFilters: ["*.json"]
        showDirs: false
    }
    Text { width: parent.width; color: "#c5c6ca"; wrapMode: Text.Wrap; text: "Drop a JSON palette in the themes folder, then select it below." }
    Repeater {
        model: view.folderReady ? files : null
        SettingsButton {
            required property string fileName
            required property string filePath
            width: view.width
            text: "Import  ·  " + fileName
            enabled: !file.running
            onClicked: { file.reading=true; file.command=["head","-c","65536","--",filePath]; file.running=true }
        }
    }
    Text { width: parent.width; color: "#c5c6ca"; wrapMode: Text.Wrap; text: Theme.saveError || view.message; visible: !!text }
    SettingsButton { width: view.width; text: "Apply palette"; enabled: Theme.ready && !Theme.saving; onClicked: Theme.save() }
}
