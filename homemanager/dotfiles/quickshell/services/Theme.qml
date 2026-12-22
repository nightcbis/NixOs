pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: theme
    // The Original preset stays independent of the editable palette in theme.nix.
    readonly property var defaults: ({
        edge: "#505258", middle: "#333539", center: "#242528",
        text: "#ececee", muted: "#b9babc", clock: "#ffffff",
        focus: "#d6d6d6", focusText: "#202020", inactive: "#414347",
        accent: "#94e2d5", warning: "#f2c982", danger: "#ff8899",
        gameMode: "#ff6060",
        borderStart: "#B9BABC", borderEnd: "#333539", borderInactive: "#000000"
    })
    // Keep controls legible even while previewing low-contrast colors.
    readonly property var controls: ({
        background: "#232529", field: "#17181a", outline: "#484b51",
        text: defaults.text, muted: defaults.muted, hint: "#c5c6ca", error: "#ffacb7",
        button: "#383a40", hover: "#53565b", primary: "#bdeadc",
        primaryHover: "#d0f7ed", primaryText: "#182925", selection: defaults.focus
    })
    readonly property color divider: dark ? "#24ffffff" : "#24000000"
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
    function mix(a, b, weight) {
        const channel = i => Math.round(parseInt(a.slice(i,i+2),16) * (1-weight)
            + parseInt(b.slice(i,i+2),16) * weight).toString(16).padStart(2, "0")
        return "#" + channel(1) + channel(3) + channel(5)
    }
    function ratio(a, b) {
        return (Math.max(a,b)+0.05)/(Math.min(a,b)+0.05)
    }
    // Move only as far toward the contrasting shade as the text needs.
    function readable(fg, bg) {
        if (!Prefs.data.contrast) return fg
        const base = luminance(bg)
        if (ratio(luminance(fg), base) >= 4.5) return fg
        const end = base > 0.179 ? "#000000" : "#ffffff"
        let low = 0, high = 1
        for (let i = 0; i < 8; ++i) {
            const mid = (low + high) / 2
            if (ratio(luminance(mix(fg, end, mid)), base) >= 4.5) high = mid
            else low = mid
        }
        return mix(fg, end, high)
    }

    // Test each stop against the worst wallpaper for the chosen text polarity.
    // Increase opacity only where needed, leaving headroom for secondary text.
    readonly property bool dark: luminance(colors.center) <= 0.179
    function surfaceStop(hex) {
        const paper = dark ? "#ffffff" : "#000000"
        const limit = dark ? 0.11 : 0.28
        const safe = c => dark ? luminance(c) <= limit : luminance(c) >= limit
        let opacity = Prefs.data.opacity / 100
        if (Prefs.data.contrast && !safe(mix(paper, hex, opacity))) {
            const solid = safe(hex)
            let low = solid ? opacity : 0, high = 1
            const start = solid ? paper : hex
            const end = solid ? hex : (dark ? "#000000" : "#ffffff")
            for (let i = 0; i < 8; ++i) {
                const mid = (low + high) / 2
                if (safe(mix(start, end, mid))) high = mid
                else low = mid
            }
            if (!solid) hex = mix(start, end, high)
            opacity = solid ? high : 1
        }
        const channel = i => parseInt(hex.slice(i,i+2),16) / 255
        return { color: Qt.rgba(channel(1),channel(3),channel(5),opacity),
                 backing: mix(paper, hex, opacity), opacity }
    }
    readonly property var edge: surfaceStop(colors.edge)
    readonly property var middle: surfaceStop(colors.middle)
    readonly property var center: surfaceStop(colors.center)
    readonly property string backing: [edge, middle, center].map(s => s.backing)
        .sort((a,b) => dark ? luminance(b)-luminance(a) : luminance(a)-luminance(b))[0]
    function ink(fg) { return readable(fg, backing) }
    readonly property string foreground: ink(colors.text)
    readonly property string secondary: ink(colors.muted)
    readonly property string centerText: readable(colors.text, center.backing)
    readonly property string centerMuted: readable(colors.muted, center.backing)
    readonly property string selectedText: readable(colors.focusText, colors.focus)
    readonly property string hover: mix(colors.inactive, colors.focus, 0.13)
    readonly property string visibleWorkspace: mix(colors.inactive, colors.focus, 0.24)
    readonly property string gameBackground: luminance(colors.gameMode) > 0.179 ? "#17181a" : "#f5f5f5"
    readonly property string gameText: readable(colors.gameMode, gameBackground)
    readonly property bool saving: writer.running
    property string saveError: ""
    readonly property var helper: ["bash", Quickshell.shellPath("scripts/palette.sh")]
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
            if (code !== 0 && code !== 4) {
                theme.saveError = code === 3 ? "Palette changed. Reload before saving." : "Cannot write theme.nix in ~/Git/NixOs"
                return
            }
            theme.saved = pending
            theme.colors = pending
            if (code === 4) {
                theme.saveError = "Palette saved. Could not refresh Dunst. Save again to retry."
            } else if (theme.editor) theme.editor.dismiss()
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
