pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: theme
    readonly property var defaults: ({
        edge: "#505258", middle: "#333539", center: "#242528",
        text: "#ececee", muted: "#b9babc", clock: "#ffffff",
        focus: "#d6d6d6", focusText: "#202020", inactive: "#414347",
        accent: "#94e2d5", warning: "#f2c982", danger: "#ff8899",
        gameMode: "#ff6060",
        borderStart: "#33ccff", borderEnd: "#00ff99", borderInactive: "#595959"
    })
    readonly property var labels: ({
        edge: "Bar edges", middle: "Gradient", center: "Bar center",
        text: "Text", muted: "Secondary", clock: "Clock",
        focus: "Selected", focusText: "Selected text", inactive: "Workspace",
        accent: "Accent", warning: "Warning", danger: "Critical",
        gameMode: "GameMode",
        borderStart: "Active start", borderEnd: "Active end", borderInactive: "Inactive"
    })
    property var editor: null
    property var saved: defaults
    property var colors: saved
    function luminance(hex) {
        const channel = i => {
            const c = parseInt(hex.slice(i,i+2),16) / 255
            return c <= 0.04045 ? c/12.92 : Math.pow((c+0.055)/1.055,2.4)
        }
        return channel(1)*0.2126 + channel(3)*0.7152 + channel(5)*0.0722
    }
    function readable(fg,bg) {
        if (!Prefs.data.contrast) return fg
        const a = luminance(fg), b = luminance(bg)
        return (Math.max(a,b)+0.05)/(Math.min(a,b)+0.05) >= 4.5 ? fg : b > 0.179 ? "#000000" : "#ffffff"
    }
    readonly property string foreground: readable(colors.text,colors.edge)
    readonly property string secondary: readable(colors.muted,colors.edge)
    readonly property bool saving: writer.running
    property string saveError: ""
    readonly property var helper: ["bash", Quickshell.shellPath("palette.sh")]
    Process {
        id: reader
        command: theme.helper.concat(["read"], Object.keys(theme.defaults))
        running: true
        stdout: StdioCollector { id: paletteText }
        onExited: code => {
            const values = {}
            for (const line of paletteText.text.trim().split("\n")) {
                const [key, value] = line.split("=")
                if (/^#[0-9a-f]{6}$/i.test(value)) values[key] = value
            }
            if (code !== 0 || !Object.keys(theme.defaults).every(k => values[k])) {
                theme.saveError = "Check theme.nix and reload Quickshell"
                return
            }
            theme.saved = values
            theme.colors = values
            theme.ready = true
            preview.restart()
        }
    }
    Process {
        id: writer
        property var pending
        onExited: code => {
            if (code !== 0) {
                theme.saveError = code === 3 ? "Palette changed. Reload before saving." : "Cannot write theme.nix in ~/Git/NixOs"
                return
            }
            theme.saved = pending
            theme.colors = pending
            if (theme.editor) theme.editor.dismiss()
        }
    }
    // Hyprland uses RRGGBBAA, while the picker stores opaque RGB.
    readonly property string borderSpec: [colors.borderStart, colors.borderEnd, colors.borderInactive].join(",")
    property bool ready: false
    property string borderError: ""
    property string applied: ""
    onBorderSpecChanged: if (ready) preview.restart()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && theme.ready) {
                theme.applied = ""
                preview.restart()
            }
        }
    }
    Timer {
        id: preview
        interval: 60
        onTriggered: {
            if (apply.running || theme.applied === theme.borderSpec) return
            const values = theme.borderSpec.split(",")
            if (!values.every(c => /^#[0-9a-f]{6}$/i.test(c))) return
            const rgb = values.map(c => c.slice(1))
            apply.spec = theme.borderSpec
            apply.command = ["hyprctl", "eval",
                'hl.config({general={col={active_border={colors={"rgba(' + rgb[0] +
                'ee)","rgba(' + rgb[1] + 'ee)"},angle=45},inactive_border="rgba(' +
                rgb[2] + 'aa)"}}})']
            apply.running = true
        }
    }
    Process {
        id: apply
        property string spec
        stdout: StdioCollector { id: reply }
        onExited: code => {
            const ok = code === 0 && reply.text.trim() === "ok"
            theme.borderError = ok ? "" : "Could not apply Hyprland borders"
            theme.applied = ok ? spec : ""
            if (spec !== theme.borderSpec) preview.restart()
        }
    }
    function change(key, value) {
        if (!/^#[0-9a-f]{6}$/i.test(value)) return
        const next = Object.assign({}, colors)
        next[key] = value
        colors = next
    }
    function save() {
        if (!ready || saving) return
        saveError = ""
        writer.pending = colors
        const edits = Object.keys(defaults).map(k => [k, saved[k], colors[k]].join(":"))
        writer.command = helper.concat(["save"], edits)
        writer.running = true
    }
}
