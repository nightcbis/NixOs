import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: view
    required property bool active
    // A previous file read must not overwrite a newer choice or a closed preview.
    property int revision: 0
    onActiveChanged: if (!active) ++revision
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
        if (!active) return
        ++revision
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
    function savePreset(key) {
        if (file.running || !validName(key) || hasPreset(key)) return
        file.key = key
        file.palette = Object.assign({}, Theme.colors)
        file.action = "save"
        // Publish the completed file without overwriting an unrelated import.
        file.command = ["bash", "-c", `
            set -eu
            mkdir -p -- "$1"
            target="$1/$2.json"
            tmp=$(mktemp "$1/.preset.XXXXXXXX")
            trap 'rm -f -- "$tmp"' EXIT
            printf '%s\\n' "$3" > "$tmp"
            if ! ln -T -- "$tmp" "$target" 2>/dev/null; then
                [[ -f $target && ! -L $target ]] || exit 1
                cmp -s -- "$tmp" "$target" || exit 2
            fi
        `, "save", directory, key, JSON.stringify(file.palette, null, 2)]
        file.running = true
    }
    function validName(key) {
        return /^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,39}$/.test(key)
    }
    function hasPreset(key) {
        return Object.prototype.hasOwnProperty.call(Prefs.presets, key)
    }
    function removePreset(key) {
        if (file.running || !validName(key) || !hasPreset(key)) return
        file.key = key
        file.action = "delete"
        // Older presets may have no export. Keep unrelated same-name files.
        file.command = ["bash", "-c", `
            target="$1/$2.json"
            [[ -e $target || -L $target ]] || exit 0
            [[ -f $target && ! -L $target ]] || exit 2
            printf '%s\\n' "$3" | cmp -s - "$target" || exit 2
            rm -- "$target"
        `, "delete", directory, key, JSON.stringify(Prefs.presets[key], null, 2)]
        file.running = true
    }
    Process {
        id: file
        property int readRevision
        property string action
        property string key
        property var palette
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (action === "read" && (!view.active || readRevision !== view.revision)) return
            if (code !== 0) {
                view.message = code === 2 && action !== "read"
                    ? key + ".json differs. Rename it first or choose another name."
                    : "Could not " + action + " the palette file."
                return
            }
            if (action === "read") {
                try { view.use(JSON.parse(output.text)) } catch(e) { view.message = "Invalid JSON palette." }
            } else {
                Prefs.preset(key, action === "save" ? palette : null)
                view.message = action === "save" ? "Saved " + key + " and exported " + key + ".json." : "Deleted " + key + "."
            }
        }
    }
    Text { text: "Theme presets"; color: Theme.controls.text; font.pixelSize: 17; font.weight: Font.DemiBold }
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
    PanelField {
        id: name
        width: parent.width
        placeholderText: "New preset name"
        maximumLength: 40
        validator: RegularExpressionValidator { regularExpression: /[a-zA-Z0-9][a-zA-Z0-9 _-]{0,39}/ }
    }
    SettingsButton {
        width: view.width
        text: "Save preset"
        enabled: name.acceptableInput && !file.running && !view.hasPreset(name.text)
        onClicked: view.savePreset(name.text)
    }
    Repeater {
        model: Object.keys(Prefs.presets)
        Row {
            required property string modelData
            spacing: 6
            SettingsButton { width: view.width - 92; text: modelData; onClicked: view.use(Prefs.presets[modelData]) }
            SettingsButton {
                width: 86; text: guard.running ? "Confirm" : "Delete"
                enabled: !file.running
                Timer { id: guard; interval: 3000 }
                onClicked: { if (guard.running) view.removePreset(modelData); else guard.restart() }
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
    Text { width: parent.width; color: Theme.controls.hint; wrapMode: Text.Wrap; text: "Drop a JSON palette in the themes folder, then select it below." }
    Repeater {
        model: view.folderReady ? files : null
        SettingsButton {
            required property string fileName
            required property string filePath
            width: view.width
            visible: !view.hasPreset(fileName.slice(0, -5))
            text: "Import  ·  " + fileName
            enabled: !file.running
            onClicked: {
                file.readRevision = view.revision
                file.action = "read"
                file.command = ["head", "-c", "65536", "--", filePath]
                file.running = true
            }
        }
    }
    Text { width: parent.width; color: Theme.controls.hint; wrapMode: Text.Wrap; text: Theme.saveError || view.message; visible: !!text }
    SettingsButton { width: view.width; text: "Apply palette"; enabled: Theme.ready && !Theme.saving && !file.running; onClicked: Theme.save() }
}
