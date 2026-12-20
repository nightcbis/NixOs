//@ pragma UseQApplication
import QtQuick
import QtQuick.Shapes
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

ShellRoot {
    id: root
    readonly property int barHeight: 34
    // Continue the taskbar gradient in screen coordinates across the join.
    component JoinedGradient: LinearGradient {
        required property real start
        required property real span
        x1: start
        x2: start + span
        y1: 0
        y2: 0
        GradientStop { position: 0; color: Theme.colors.edge }
        GradientStop { position: 0.24; color: Theme.colors.middle }
        GradientStop { position: 0.5; color: Theme.colors.center }
        GradientStop { position: 0.76; color: Theme.colors.middle }
        GradientStop { position: 1; color: Theme.colors.edge }
    }

    // Leave the top edge open. The two curves meet the bar horizontally.
    component DrawerShape: Shape {
        id: surface
        required property real flare
        required property real gradientStart
        required property real barWidth
        readonly property real corner: Math.min(12, height / 2)
        readonly property real leftEdge: flare + 0.5
        readonly property real rightEdge: width - leftEdge
        visible: height > 1
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1
            strokeColor: "#24ffffff"
            fillGradient: JoinedGradient {
                start: surface.gradientStart
                span: surface.barWidth
            }
            startX: 0; startY: 0.5
            PathQuad { controlX: surface.leftEdge; controlY: 0.5; x: surface.leftEdge; y: surface.flare }
            PathLine { x: surface.leftEdge; y: surface.height - surface.corner }
            PathQuad { controlX: surface.leftEdge; controlY: surface.height - 0.5; x: surface.leftEdge + surface.corner; y: surface.height - 0.5 }
            PathLine { x: surface.rightEdge - surface.corner; y: surface.height - 0.5 }
            PathQuad { controlX: surface.rightEdge; controlY: surface.height - 0.5; x: surface.rightEdge; y: surface.height - surface.corner }
            PathLine { x: surface.rightEdge; y: surface.flare }
            PathQuad { controlX: surface.rightEdge; controlY: 0.5; x: surface.width; y: 0.5 }
        }
    }

    SleepPrompt { id: sleepPrompt }
    IpcHandler {
        target: "power"
        function askSleep(): void { sleepPrompt.ask() }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            if (root.outputs.length) launcher.toggle(root.outputs[0])
        }
    }

    PanelWindow {
        id: launcher
        visible: false
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        readonly property int barBottom: root.barHeight

        // Keep the bar under the pointer so closing doesn't cause another hover entry.
        mask: Region {
            y: launcher.barBottom
            width: launcher.width
            height: Math.max(0, launcher.height - launcher.barBottom)
        }

        function toggle(output) {
            if (visible) {
                visible = false
                return
            }
            screen = output
            search.clear()
            results.currentIndex = 0
            results.positionViewAtBeginning()
            visible = true
            reveal.restart()
            search.forceActiveFocus()
        }

        FileView {
            id: historyFile
            readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
            path: stateHome + "/quickshell/launcher-recent-apps.txt"
            blockLoading: true
            blockWrites: true
            printErrors: false
            onLoadFailed: error => {
                if (error !== FileViewError.FileNotFound)
                    console.warn("Cannot read launcher history", FileViewError.toString(error))
            }
            onSaveFailed: error => console.warn("Cannot save launcher history", FileViewError.toString(error))
        }
        readonly property var recentIds: historyFile.text().split("\n").filter(Boolean)

        function launch(app) {
            if (!app) return
            visible = false
            app.execute()
            const ids = [app.id, ...recentIds.filter(id => id !== app.id)]
            historyFile.setText(ids.slice(0, 8).join("\n"))
        }

        readonly property string query: search.text.trim().toLowerCase()
        readonly property var apps: DesktopEntries.applications.values.slice()
            .sort((a, b) => a.name.localeCompare(b.name))
        readonly property var matches: {
            if (!query)
                return recentIds.map(id => apps.find(app => app.id === id)).filter(Boolean)
            const first = [], rest = []
            for (const app of apps) {
                const name = app.name.toLowerCase()
                if (name.startsWith(query)) first.push(app)
                else if (name.includes(query) || app.genericName.toLowerCase().includes(query)
                         || app.keywords.some(k => k.toLowerCase().includes(query))) rest.push(app)
            }
            return first.concat(rest)
        }

        MouseArea { anchors.fill: parent; onClicked: launcher.visible = false }
        Rectangle {
            anchors { fill: parent; topMargin: launcher.barBottom }
            color: "#40000000"
        }
        DrawerShape {
            id: outline
            flare: Math.min(24, drawer.x, drawer.height / 2)
            x: drawer.x - flare
            y: drawer.y - 1
            width: drawer.width + 2 * flare
            height: drawer.height
            gradientStart: -x
            barWidth: launcher.width
        }
        Item {
            id: drawer
            anchors {
                top: parent.top
                topMargin: launcher.barBottom
                horizontalCenter: parent.horizontalCenter
            }
            width: Math.min(540, parent.width - 32)
            readonly property real fullHeight: Math.min(456, parent.height - launcher.barBottom - 16)
            property real progress: 0
            height: fullHeight * progress
            clip: true
            NumberAnimation {
                id: reveal
                target: drawer
                property: "progress"
                from: 0
                to: 1
                duration: 200
                easing.type: Easing.OutCubic
            }
            MouseArea { anchors.fill: parent }

            TextInput {
                id: search
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                color: "#ffffff"
                font.pixelSize: 19
                clip: true
                focus: true
                selectByMouse: true
                Text {
                    visible: !search.text && !search.preeditText
                    text: "Search applications…"
                    color: Theme.colors.muted
                    font: search.font
                }
                onTextChanged: {
                    results.currentIndex = 0
                    results.positionViewAtBeginning()
                }
                Keys.onEscapePressed: launcher.visible = false
                Keys.onDownPressed: results.incrementCurrentIndex()
                Keys.onUpPressed: results.decrementCurrentIndex()
                onAccepted: launcher.launch(launcher.matches[results.currentIndex])
            }
            Rectangle {
                y: 62
                width: parent.width
                height: 1
                color: "#24ffffff"
            }
            ListView {
                id: results
                anchors { fill: parent; margins: 10; topMargin: 70 }
                clip: true
                model: launcher.matches
                keyNavigationWraps: true
                highlightMoveDuration: 80
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: results.width
                    height: 47
                    radius: 8
                    color: ListView.isCurrentItem ? "#33ffffff" : mouse.containsMouse ? "#20ffffff" : "transparent"
                    IconImage {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        implicitSize: 28
                        id: appIcon
                        source: Quickshell.iconPath(row.modelData.icon, true)
                    }
                    Text {
                        anchors.centerIn: appIcon
                        visible: !appIcon.source.toString()
                        text: row.modelData.name.charAt(0).toUpperCase()
                        color: "#dedfe1"
                        font.pixelSize: 18
                    }
                    Text {
                        anchors { left: parent.left; leftMargin: 54; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 15
                        color: Theme.colors.text
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcher.launch(row.modelData)
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: results.count === 0
                text: launcher.query ? "No applications found" : "No recent apps yet. Type to search."
                color: Theme.colors.muted
            }
        }
    }

    property string cpu
    property var cpuHistory: []
    property real ramTotal: -1
    property real ramAvailable: -1
    property bool gameModeActive: false

    // Reading the count must not start an idle GameMode daemon.
    Process {
        id: gameModeCheck
        command: ["busctl", "--user", "--auto-start=no", "get-property",
                  "com.feralinteractive.GameMode", "/com/feralinteractive/GameMode",
                  "com.feralinteractive.GameMode", "ClientCount"]
        stdout: StdioCollector { id: gameModeCount }
        stderr: StdioCollector {}
        onExited: code => {
            root.gameModeActive = code === 0 && Number(gameModeCount.text.trim().split(" ")[1]) > 0
        }
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!gameModeCheck.running) gameModeCheck.running = true
    }

    property var status: ["", "", "", ""]
    // Keep the same player available for Resume, even with multiple paused apps.
    readonly property var playing: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var lastPlaying: null
    onPlayingChanged: if (playing) lastPlaying = playing
    readonly property var player: playing ?? (lastPlaying?.playbackState === MprisPlaybackState.Paused
        ? lastPlaying : Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Paused) ?? null)

    readonly property int iconWidth: 23
    component PanelIcon: Chip {
        width: root.iconWidth
        Accessible.name: hint
        Accessible.role: Accessible.Button
        opacity: enabled ? 1 : 0.4
    }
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
    SystemClock { id: clock; precision: SystemClock.Seconds }

    Process {
        running: true
        command: ["gawk", "-f", Quickshell.shellPath("cpu.awk")]
        stdout: SplitParser {
            onRead: data => {
                const fields = data.split("\t")
                // The first /proc/stat reading is an average since boot.
                const usage = parseInt(fields[0].split(" ").pop(), 10)
                if (root.cpu && isFinite(usage)) {
                    const time = Date.now()
                    root.cpuHistory = root.cpuHistory.filter(p => p.time > time - 60000 && p.time < time)
                        .concat([{time, usage: Math.max(0, Math.min(100, usage))}])
                }
                root.cpu = fields[0]
                root.ramTotal = Number(fields[1])
                root.ramAvailable = Number(fields[2])
            }
        }
    }
    Process {
        running: true
        command: ["bash", Quickshell.shellPath("status.sh")]
        stdout: SplitParser { onRead: data => root.status = data.split("\t") }
    }

    readonly property var outputs: Quickshell.screens.filter(s => ["DP-1", "eDP-1"].includes(s.name))

    Variants {
        model: root.outputs
        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            implicitHeight: root.barHeight
            color: "transparent"

            PanelSurface {
                readonly property bool launching: launcher.visible && launcher.screen === panel.screen
                gapStart: launching ? (width - outline.width) / 2
                    : cpuPopup.visible ? cpuPopup.anchor.rect.x
                    : paletteWindow.visible ? width - paletteWindow.width - 12
                    : bluetoothPopup.visible ? bluetoothPopup.anchor.rect.x
                    : clipboardPopup.visible ? clipboardPopup.anchor.rect.x
                    : networkPopup.visible ? width - networkPopup.width - 12
                    : micPopup.visible ? micPopup.anchor.rect.x
                    : audioPopup.visible ? audioPopup.anchor.rect.x
                    : batteryPopup.visible ? batteryPopup.anchor.rect.x
                    : calendarPopup.visible ? calendarPopup.anchor.rect.x : width
                gapWidth: launching ? outline.width : cpuPopup.visible ? cpuPopup.width
                    : paletteWindow.visible ? paletteWindow.width
                    : bluetoothPopup.visible ? bluetoothPopup.width
                    : clipboardPopup.visible ? clipboardPopup.width
                    : networkPopup.visible ? networkPopup.width : micPopup.visible ? micPopup.width
                    : audioPopup.visible ? audioPopup.width
                    : batteryPopup.visible ? batteryPopup.width
                    : calendarPopup.visible ? calendarPopup.width : 0
            }

            Row {
                id: left
                x: 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: Hyprland.workspaces
                    Chip {
                        required property var modelData
                        visible: modelData.id > 0
                        text: modelData.name && modelData.name !== String(modelData.id)
                            ? modelData.id + " - " + modelData.name
                            : String(modelData.id)
                        actionable: true
                        selected: modelData.focused
                        color: modelData.focused ? Theme.colors.focus
                             : modelData.active ? "#64676c"
                             : hovered ? "#53565b" : Theme.colors.inactive
                        ink: modelData.focused ? Theme.colors.focusText : "#fafafa"
                        border.width: hovered ? 1 : 0
                        border.color: "#80ececee"
                        onClicked: modelData.activate()
                    }
                }
                Chip {
                    id: cpuChip
                    text: "  " + root.cpu + (root.gameModeActive ? "   Gamemode active" : "")
                    ink: root.gameModeActive ? Theme.colors.gameMode : Theme.colors.text
                    actionable: false
                    PopupWindow {
                        id: cpuPopup
                        property var activity: []
                        Process {
                            running: cpuPopup.visible
                            command: ["gawk", "-f", Quickshell.shellPath("activity.awk")]
                            stdout: SplitParser { onRead: data => cpuPopup.activity = data.split("\t") }
                        }
                        anchor.window: panel
                        anchor.rect.x: Math.round(Math.max(12, Math.min(panel.width - width - 12, left.x + cpuChip.x + (cpuChip.width - width) / 2)))
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 416
                        implicitHeight: cpuContent.implicitHeight + 34
                        color: "transparent"
                        property bool open: false
                        readonly property bool hovered: cpuChip.hovered || cpuHover.hovered
                        visible: open && !launcher.visible
                        onHoveredChanged: {
                            if (hovered && !Theme.editor) {
                                cpuDelay.stop()
                                batteryPopup.open = false
                                bluetoothPopup.open = false
                                networkPopup.close()
                                clipboardPopup.open = false
                                calendarPopup.open = false
                                audioPopup.open = false
                                open = true
                            } else cpuDelay.restart()
                        }
                        Timer { id: cpuDelay; interval: 300; onTriggered: cpuPopup.open = false }
                        HoverHandler { id: cpuHover; parent: cpuPopup.contentItem; blocking: false }
                        onVisibleChanged: {
                            activity = []
                            if (visible) cpuReveal.restart()
                        }
                        DrawerShape {
                            id: cpuSurface
                            property real progress: 0
                            width: cpuPopup.width
                            height: cpuPopup.height * progress
                            flare: 24
                            gradientStart: -cpuPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: cpuReveal
                                target: cpuSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: cpuPopup.width - 80
                            height: Math.max(0, cpuSurface.height - 28)
                            clip: true
                            Column {
                                id: cpuContent
                                width: parent.width
                                spacing: 6
                                Text {
                                    text: "CPU usage  ·  " + root.cpu.split(" ").pop()
                                    color: Theme.colors.text
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                }
                                Canvas {
                                    id: cpuChart
                                    width: parent.width
                                    height: 85
                                    readonly property var samples: cpuPopup.visible ? root.cpuHistory : []
                                    readonly property string accent: Theme.colors.accent
                                    onSamplesChanged: if (cpuPopup.visible) requestPaint()
                                    onAccentChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        const right = width - 38
                                        const bottom = height - 19
                                        const y = value => bottom - value * (bottom - 7) / 100
                                        ctx.font = "11px Roboto"
                                        ctx.fillStyle = Theme.colors.muted
                                        ctx.textAlign = "right"
                                        for (const tick of [0, 50, 100]) {
                                            ctx.fillText(tick + "%", width, y(tick) + 4)
                                            ctx.beginPath()
                                            ctx.moveTo(0, y(tick))
                                            ctx.lineTo(right, y(tick))
                                            ctx.lineWidth = 1
                                            ctx.strokeStyle = "#35ffffff"
                                            ctx.stroke()
                                        }
                                        ctx.fillText("Now", right, height - 2)
                                        ctx.textAlign = "left"
                                        ctx.fillText("60 s ago", 0, height - 2)
                                        if (!samples.length) return
                                        const last = samples[samples.length - 1]
                                        const x = t => right - (last.time - t) * right / 60000
                                        ctx.beginPath()
                                        ctx.moveTo(x(samples[0].time), y(samples[0].usage))
                                        for (const point of samples) ctx.lineTo(x(point.time), y(point.usage))
                                        ctx.lineWidth = 2
                                        ctx.lineJoin = "round"
                                        ctx.strokeStyle = accent
                                        ctx.stroke()
                                        ctx.lineTo(right, bottom)
                                        ctx.lineTo(x(samples[0].time), bottom)
                                        ctx.closePath()
                                        ctx.fillStyle = accent
                                        ctx.globalAlpha = 0.15
                                        ctx.fill()
                                        ctx.globalAlpha = 1
                                        ctx.beginPath()
                                        ctx.arc(right, y(last.usage), 3, 0, Math.PI * 2)
                                        ctx.fill()
                                    }
                                }
                                Column {
                                    id: memory
                                    width: parent.width
                                    spacing: 5
                                    readonly property bool valid: root.ramTotal > 0 && root.ramAvailable >= 0 && root.ramAvailable <= root.ramTotal
                                    readonly property real used: root.ramTotal - root.ramAvailable
                                    readonly property real fraction: valid ? used / root.ramTotal : 0
                                    Item {
                                        width: parent.width
                                        height: 18
                                        Text {
                                            text: "Memory"
                                            color: Theme.colors.text
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                        }
                                        Text {
                                            anchors.right: parent.right
                                            color: Theme.colors.text
                                            font.pixelSize: 13
                                            text: memory.valid ? (memory.used / 1048576).toFixed(1) + " / "
                                                + (root.ramTotal / 1048576).toFixed(1) + " GiB  ·  "
                                                + Math.round(memory.fraction * 100) + "%" : "Unavailable"
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: 5
                                        radius: 3
                                        color: "#40000000"
                                        Rectangle {
                                            width: parent.width * memory.fraction
                                            height: parent.height
                                            radius: 3
                                            color: memory.fraction >= 0.9 ? Theme.colors.warning : Theme.colors.accent
                                        }
                                    }
                                }
                                Column {
                                    id: gameStats
                                    visible: root.gameModeActive
                                    width: parent.width
                                    spacing: 4
                                    property var fields: []
                                    Process {
                                        running: cpuPopup.visible && root.gameModeActive
                                        command: ["bash", Quickshell.shellPath("status.sh"), "gaming"]
                                        stdout: SplitParser { onRead: line => gameStats.fields = line.split("\t") }
                                        onExited: gameStats.fields = []
                                    }
                                    Text {
                                        text: "GameMode" + (gameStats.fields[2] ? "  ·  " + gameStats.fields[2] : "")
                                        color: Theme.colors.gameMode
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                        text: gameStats.fields[1] || (gameStats.fields.length ? "Client names unavailable" : "Checking registered clients…")
                                        color: Theme.colors.text
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.Wrap
                                        text: gameStats.fields[0] || ""
                                        color: Theme.colors.muted
                                        font.pixelSize: 12
                                    }
                                }
                                Rectangle { width: parent.width; height: 1; color: "#24ffffff" }
                                Text {
                                    text: "Top processes  ·  CPU (2 s)"
                                    color: Theme.colors.muted
                                    font.pixelSize: 12
                                }
                                Repeater {
                                    model: 3
                                    Item {
                                        required property int index
                                        width: cpuContent.width
                                        height: 16
                                        Text {
                                            width: parent.width - 54
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                            color: Theme.colors.text
                                            font.pixelSize: 13
                                            text: cpuPopup.activity[index * 2] || (index ? "" : cpuPopup.activity.length ? "Idle" : "Sampling…")
                                        }
                                        Text {
                                            anchors.right: parent.right
                                            color: "#dedfe1"
                                            font.pixelSize: 13
                                            text: cpuPopup.activity[index * 2 + 1] ? cpuPopup.activity[index * 2 + 1] + "%" : ""
                                        }
                                    }
                                }
                                StorageView { width: cpuContent.width; active: cpuPopup.visible }
                                Chip {
                                    width: parent.width
                                    text: "Open Task Manager OG"
                                    command: ["tmog"]
                                    onClicked: cpuPopup.open = false
                                }
                            }
                        }
                    }
                }
                Row {
                    id: media
                    visible: !!root.player
                    spacing: 2
                    PanelIcon {
                        Accessible.name: "Previous"
                        text: "󰒮"
                        actionable: true
                        enabled: !!root.player?.canGoPrevious
                        onClicked: root.player?.previous()
                    }
                    PanelIcon {
                        Accessible.name: root.player?.isPlaying ? "Pause" : "Play"
                        text: root.player?.isPlaying ? "󰏤" : "󰐊"
                        actionable: true
                        enabled: !!root.player?.canTogglePlaying
                        onClicked: root.player?.togglePlaying()
                    }
                    PanelIcon {
                        Accessible.name: "Next"
                        text: "󰒭"
                        actionable: true
                        enabled: !!root.player?.canGoNext
                        onClicked: root.player?.next()
                    }
                }
            }

            Chip {
                anchors.centerIn: parent
                text: Hyprland.activeToplevel?.title || "Applications"
                actionable: true
                Accessible.role: Accessible.Button
                Accessible.name: "Open application launcher"
                onHoveredChanged: {
                    if (hovered && !launcher.visible && !Theme.editor) titleDelay.restart()
                    else titleDelay.stop()
                }
                Timer {
                    interval: 180
                    id: titleDelay
                    onTriggered: if (!launcher.visible) launcher.toggle(panel.screen)
                }
                width: Math.min(Math.max(44, implicitWidth), Math.max(0, panel.width - 2 * Math.max(left.x + left.width, right.width + right.anchors.rightMargin) - 22))
                visible: width > 40
            }

            Row {
                id: right
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Repeater {
                    id: trayItems
                    model: SystemTray.items
                    Item {
                        id: tray
                        required property var modelData
                        width: 31
                        height: 28
                        IconImage { anchors.centerIn: parent; implicitSize: 18; source: tray.modelData.icon }
                        // Electron can publish a generic Chromium tray ID. Check the
                        // menu before associating such an icon with ChatGPT.
                        QsMenuOpener {
                            id: appMenu
                            menu: tray.modelData.id.startsWith("chrome_status_icon_") && tray.modelData.hasMenu
                                ? tray.modelData.menu : null
                        }
                        QsMenuAnchor {
                            id: contextMenu
                            menu: tray.modelData.menu
                            anchor.window: panel
                            anchor.rect.x: tray.mapToItem(panel.contentItem, 0, 0).x
                            anchor.rect.y: panel.height
                        }
                        function openApp() {
                            const item = modelData
                            const openChat = appMenu.children.values.find(e => e.text.replace(/&/g, "") === "Open ChatGPT")
                            const appId = openChat ? "chatgpt" : item.id.toLowerCase().replace(/_status_icon_\d+$/, "")
                            const window = ToplevelManager.toplevels.values.find(w =>
                                appId && w.appId.toLowerCase() === appId && !w.parent)
                            if (window) {
                                if (window.minimized) window.minimized = false
                                window.activate()
                            } else if (openChat?.enabled) {
                                openChat.triggered()
                            } else if (appId === "steam") {
                                Quickshell.execDetached(["steam", "steam://open/main"])
                            } else if (item.onlyMenu && item.hasMenu) {
                                contextMenu.open()
                            } else {
                                item.activate()
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: event => {
                                if (event.button === Qt.MiddleButton) tray.modelData.secondaryActivate()
                                else if (event.button === Qt.RightButton) {
                                    if (tray.modelData.hasMenu && !contextMenu.visible) contextMenu.open()
                                } else tray.openApp()
                            }
                        }
                    }
                }
                Item {
                    visible: trayItems.count > 0
                    width: 15
                    height: 28
                    Rectangle {
                        anchors.centerIn: parent
                        width: 1
                        height: 18
                        color: "#50ffffff"
                    }
                }
                PanelIcon {
                    id: bluetoothChip
                    text: radios.connected ? "󰂱" : radios.powered ? "󰂯" : "󰂲"
                    hint: "Bluetooth"
                    actionable: false
                    onHoveredChanged: if (hovered && !launcher.visible && !Theme.editor) bluetoothPopup.open = true
                    PopupWindow {
                        id: bluetoothPopup
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 374
                        implicitHeight: radios.implicitHeight + 32
                        color: "transparent"
                        property bool open: false
                        visible: open && !launcher.visible
                        onVisibleChanged: {
                            if (visible) {
                                clipboardPopup.open = false
                                cpuPopup.open = false
                                networkPopup.close()
                                audioPopup.open = batteryPopup.open = calendarPopup.open = false
                                btReveal.restart()
                            } else open = false
                        }
                        HoverHandler { id: btHover; parent: bluetoothPopup.contentItem; blocking: false }
                        Timer {
                            interval: 350
                            running: bluetoothPopup.open && !bluetoothChip.hovered && !btHover.hovered
                            onTriggered: bluetoothPopup.open = false
                        }
                        DrawerShape {
                            id: btSurface
                            property real progress: 0
                            width: bluetoothPopup.width
                            height: bluetoothPopup.height * progress
                            flare: 24
                            gradientStart: -bluetoothPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: btReveal
                                target: btSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: bluetoothPopup.width - 80
                            height: Math.max(0, btSurface.height - 28)
                            clip: true
                            BluetoothView {
                                id: radios
                                width: parent.width
                                onCloseRequested: bluetoothPopup.open = false
                            }
                        }
                    }
                }
                PanelIcon {
                    id: clipboardChip
                    text: ""
                    hint: "Clipboard history"
                    actionable: false
                    onHoveredChanged: if (hovered && !launcher.visible && !Theme.editor) clipboardPopup.open = true
                    PopupWindow {
                        id: clipboardPopup
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 374
                        implicitHeight: clips.implicitHeight + 32
                        color: "transparent"
                        property bool open: false
                        visible: open && !launcher.visible
                        onVisibleChanged: {
                            if (visible) {
                                bluetoothPopup.open = false
                                cpuPopup.open = false
                                networkPopup.close()
                                audioPopup.open = batteryPopup.open = calendarPopup.open = false
                                clipReveal.restart()
                            } else open = false
                        }
                        HoverHandler { id: clipHover; parent: clipboardPopup.contentItem; blocking: false }
                        Timer {
                            interval: 350
                            running: clipboardPopup.open && !clipboardChip.hovered && !clipHover.hovered
                            onTriggered: clipboardPopup.open = false
                        }
                        DrawerShape {
                            id: clipSurface
                            property real progress: 0
                            width: clipboardPopup.width
                            height: clipboardPopup.height * progress
                            flare: 24
                            gradientStart: -clipboardPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: clipReveal
                                target: clipSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: clipboardPopup.width - 80
                            height: Math.max(0, clipSurface.height - 28)
                            clip: true
                            ClipboardView {
                                id: clips
                                width: parent.width
                                active: clipboardPopup.visible
                                onCloseRequested: clipboardPopup.open = false
                            }
                        }
                    }
                }
                PanelIcon {
                    hint: networkView.wired ? "ethernet" : networkView.current ? "wifi" : "disconnected"
                    text: hint.startsWith("wifi") ? "󰤢" : hint.startsWith("ethernet") ? "󰈀" : "󰤠"
                    id: networkChip
                    actionable: false
                    PanelWindow {
                        id: networkPopup
                        screen: panel.screen
                        anchors { top: true; right: true }
                        margins { top: root.barHeight - 1; right: 12 }
                        exclusionMode: ExclusionMode.Ignore
                        WlrLayershell.layer: WlrLayer.Overlay
                        WlrLayershell.keyboardFocus: expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                        implicitWidth: 374
                        implicitHeight: networkView.implicitHeight + 32
                        color: "transparent"
                        property bool expanded: false
                        property bool open: false
                        readonly property bool hovered: networkChip.hovered || netHover.hovered
                        visible: (open || expanded) && !launcher.visible
                        function close() { expanded = false; open = false }
                        onHoveredChanged: {
                            if (hovered && !Theme.editor) {
                                netDelay.stop()
                                cpuPopup.open = false
                                bluetoothPopup.open = false
                                clipboardPopup.open = false
                                audioPopup.open = false
                                batteryPopup.open = false
                                calendarPopup.open = false
                                open = true
                            } else netDelay.restart()
                        }
                        Timer { id: netDelay; interval: 300; onTriggered: networkPopup.open = false }
                        HoverHandler { id: netHover; parent: networkPopup.contentItem; blocking: false }
                        onVisibleChanged: {
                            if (visible) netReveal.restart()
                            else close()
                        }
                        DrawerShape {
                            id: netSurface
                            property real progress: 0
                            width: networkPopup.width
                            height: networkPopup.height * progress
                            flare: 24
                            gradientStart: -(panel.width - width - 12)
                            barWidth: panel.width
                            NumberAnimation {
                                id: netReveal
                                target: netSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: networkPopup.width - 80
                            height: Math.max(0, netSurface.height - 28)
                            clip: true
                            NetworkView {
                                id: networkView
                                width: parent.width
                                active: networkPopup.visible
                                expanded: networkPopup.expanded
                                onManageRequested: networkPopup.expanded = true
                                onCloseRequested: networkPopup.close()
                                Keys.onEscapePressed: networkPopup.close()
                            }
                        }
                    }
                }
                PanelIcon {
                    id: micChip
                    visible: root.microphones.length > 0
                    readonly property bool muted: root.microphones.every(n => n.audio.muted)
                    text: muted ? "" : ""
                    ink: muted ? Theme.colors.muted : "#ff6060"
                    hint: muted ? "Unmute recording inputs" : "Mute recording inputs"
                    actionable: true
                    onClicked: {
                        const mute = !muted
                        for (const n of root.microphones) n.audio.muted = mute
                    }
                    PopupWindow {
                        id: micPopup
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 350
                        implicitHeight: micInfo.implicitHeight + 32
                        color: "transparent"
                        mask: Region {}
                        visible: micChip.visible && micChip.hovered && !launcher.visible && !Theme.editor
                        onVisibleChanged: if (visible) {
                            audioPopup.open = bluetoothPopup.open = clipboardPopup.open = false
                            cpuPopup.open = batteryPopup.open = calendarPopup.open = false
                            networkPopup.close()
                        }
                        DrawerShape {
                            anchors.fill: parent
                            flare: 24
                            gradientStart: -micPopup.anchor.rect.x
                            barWidth: panel.width
                        }
                        Column {
                            id: micInfo
                            x: 40; y: 16; width: 270
                            spacing: 6
                            Text {
                                text: micChip.muted ? "Microphone muted" : "Microphone in use"
                                color: micChip.ink
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: root.recorders
                                Text {
                                    required property var modelData
                                    width: micInfo.width
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    text: modelData.properties?.["application.name"] || modelData.description || modelData.name
                                    color: Theme.colors.text
                                }
                            }
                        }
                    }
                }
                Chip {
                    id: volumeChip
                    horizontalPadding: 5
                    readonly property var audio: root.sink?.audio
                    readonly property bool headset: /headset|headphone|hs70/i.test(root.sink?.description ?? "")
                    actionable: true
                    audioControls: true
                    Accessible.name: "Toggle mute"
                    onClicked: if (audio) audio.muted = !audio.muted
                    onVolumeStep: delta => {
                        if (audio) audio.volume = Math.max(0, Math.min(1, audio.volume + delta * 0.05))
                    }
                    width: !audio || audio.muted ? root.iconWidth : implicitWidth
                    text: !audio || audio.muted ? "" : (headset ? "  " : "  ") + Math.round(audio.volume * 100) + "%"

                    PopupWindow {
                        id: audioPopup
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 360
                        implicitHeight: content.implicitHeight + 34
                        color: "transparent"
                        property bool open: false
                        readonly property bool hovered: volumeChip.hovered || audioHover.hovered
                        visible: open && !launcher.visible
                        onHoveredChanged: {
                            if (hovered && !Theme.editor) {
                                audioDelay.stop()
                                bluetoothPopup.open = false
                                cpuPopup.open = false
                                networkPopup.close()
                                clipboardPopup.open = false
                                calendarPopup.open = false
                                batteryPopup.open = false
                                open = true
                            } else audioDelay.restart()
                        }
                        Timer { id: audioDelay; interval: 300; onTriggered: audioPopup.open = false }
                        HoverHandler { id: audioHover; parent: audioPopup.contentItem; blocking: false }
                        onVisibleChanged: if (visible) audioReveal.restart()
                        DrawerShape {
                            id: audioSurface
                            property real progress: 0
                            width: audioPopup.width
                            height: audioPopup.height * progress
                            flare: 24
                            gradientStart: -audioPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: audioReveal
                                target: audioSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: 280
                            height: Math.max(0, audioSurface.height - 28)
                            clip: true
                            Column {
                                id: content
                                width: parent.width
                                spacing: 6
                                Text {
                                    text: "Audio output"
                                    color: Theme.colors.text
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                }
                                Repeater {
                                    model: root.audioOutputs
                                    Chip {
                                        required property var modelData
                                        width: content.width
                                        height: 34
                                        selected: root.sink?.name === modelData.name
                                        text: (selected ? "✓  " : "") + root.outputLabel(modelData)
                                        actionable: true
                                        enabled: !switchOutput.running
                                        onClicked: root.selectOutput(modelData)
                                    }
                                }
                                Text {
                                    visible: !root.audioOutputs.length || switchOutput.failed
                                    text: root.audioOutputs.length ? "Could not switch all audio streams" : "No audio outputs connected"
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
                                    Controls.Slider {
                                        width: 182; height: 28
                                        enabled: !!volumeChip.audio
                                        value: volumeChip.audio?.volume ?? 0
                                        Accessible.name: "Volume"
                                        onMoved: if (volumeChip.audio) volumeChip.audio.volume = value
                                    }
                                    Text {
                                        height: 28
                                        verticalAlignment: Text.AlignVCenter
                                        color: Theme.colors.text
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
                Chip {
                    id: batteryChip
                    horizontalPadding: 5
                    visible: !!root.status[0]
                    readonly property int level: Number(root.status[0])
                    text: (root.status[1] === "Charging" ? "" : "") + "  " + level + "%"
                    ink: level <= 15 ? Theme.colors.danger : level <= 30 ? Theme.colors.warning : Theme.colors.text
                    PopupWindow {
                        id: batteryPopup
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        implicitWidth: 306
                        implicitHeight: batteryContent.implicitHeight + 34
                        color: "transparent"
                        property bool open: false
                        readonly property bool hovered: batteryChip.hovered || batteryHover.hovered
                        visible: open && !launcher.visible
                        onHoveredChanged: {
                            if (hovered && !Theme.editor) {
                                batteryDelay.stop()
                                bluetoothPopup.open = false
                                cpuPopup.open = false
                                networkPopup.close()
                                clipboardPopup.open = false
                                calendarPopup.open = false
                                audioPopup.open = false
                                open = true
                            } else batteryDelay.restart()
                        }
                        Timer { id: batteryDelay; interval: 300; onTriggered: batteryPopup.open = false }
                        HoverHandler { id: batteryHover; parent: batteryPopup.contentItem; blocking: false }
                        onVisibleChanged: {
                            if (visible) batteryReveal.restart()
                        }
                        DrawerShape {
                            id: batterySurface
                            property real progress: 0
                            width: batteryPopup.width
                            height: batteryPopup.height * progress
                            flare: 24
                            gradientStart: -batteryPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: batteryReveal
                                target: batterySurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40; y: 16
                            width: 226
                            height: Math.max(0, batterySurface.height - 28)
                            clip: true
                            Column {
                                id: batteryContent
                                width: parent.width
                                spacing: 6
                                Text {
                                    width: parent.width
                                    color: Theme.colors.text
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                    text: root.status[1] + "  ·  " + batteryChip.level + "%"
                                }
                                Rectangle {
                                    width: parent.width
                                    height: 5
                                    radius: 3
                                    color: "#40000000"
                                    Rectangle {
                                        width: parent.width * batteryChip.level / 100
                                        height: parent.height
                                        radius: 3
                                        color: batteryChip.level <= 30 ? batteryChip.ink : Theme.colors.accent
                                    }
                                }
                                Text {
                                    color: "#dedfe1"
                                    font.pixelSize: 13
                                    text: {
                                        const state = root.status[1]
                                        const m = Number(root.status[2])
                                        const watts = Number(root.status[3])
                                        if (state === "Full") return "Fully charged"
                                        if (state !== "Charging" && state !== "Discharging") return "No active charge or drain"
                                        const time = (m >= 60 ? Math.floor(m / 60) + "h " : "") + m % 60 + "m"
                                        return (m > 0 ? "≈ " + time + (state === "Charging" ? " to full" : " left") : "Estimating time…")
                                            + (watts > 0 ? "  ·  " + watts.toFixed(1) + " W" : "")
                                    }
                                }
                            }
                        }
                    }
                }
                PanelIcon {
                    text: "⚙"
                    id: settingsChip
                    hint: "Settings"
                    actionable: false
                    onHoveredChanged: {
                        if (!hovered || launcher.visible || Theme.editor) return
                        bluetoothPopup.open = clipboardPopup.open = false
                        audioPopup.open = batteryPopup.open = calendarPopup.open = false
                        networkPopup.close()
                        cpuPopup.open = false
                        paletteWindow.navigate("home")
                        Theme.editor = paletteWindow
                    }
                    PanelWindow {
                        id: paletteWindow
                        property string page: "home"
                        function navigate(next) {
                            if (page === "colors" && next !== page) Theme.colors = Theme.saved
                            page = next
                            settingsScroll.contentY = 0
                            if (next === "colors") colorEditor.loadColor()
                        }
                        screen: panel.screen
                        visible: Theme.editor === paletteWindow
                        HoverHandler { id: editorHover; parent: paletteWindow.contentItem; blocking: false }
                        Timer {
                            interval: 350
                            running: paletteWindow.visible && !settingsChip.hovered && !editorHover.hovered
                            onTriggered: paletteWindow.dismiss()
                        }
                        anchors { top: true; right: true }
                        margins { top: root.barHeight - 1; right: 12 }
                        exclusionMode: ExclusionMode.Ignore
                        WlrLayershell.layer: WlrLayer.Overlay
                        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                        implicitWidth: 414
                        implicitHeight: Math.min(panel.screen.height - root.barHeight - 12, settingsContent.implicitHeight + 48)
                        color: "transparent"
                        function dismiss() {
                            Theme.colors = Theme.saved
                            Theme.editor = null
                        }
                        DrawerShape {
                            anchors.fill: parent
                            gradientStart: -(panel.width - width - 12)
                            barWidth: panel.width
                            flare: 18
                        }
                        // Keep the controls readable even when the preview has low contrast.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 23
                            anchors.topMargin: 8
                            anchors.bottomMargin: 7
                            radius: 10
                            color: "#232529"
                            Flickable {
                                id: settingsScroll
                                anchors.fill: parent
                                anchors.margins: 14
                                contentWidth: width
                                contentHeight: settingsContent.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height
                                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                                Column {
                                    id: settingsContent
                                    width: settingsScroll.width
                                    spacing: 12
                                    enabled: !Theme.saving
                                    component MenuButton: Chip {
                                        actionable: true
                                        height: 32
                                        color: hovered ? "#53565b" : "#383a40"
                                        ink: "#ececee"
                                    }
                                    MenuButton {
                                        visible: paletteWindow.page !== "home"
                                        text: "‹  Back"
                                        onClicked: paletteWindow.navigate("home")
                                    }
                                    PowerControls {
                                        id: powerControls
                                        width: parent.width
                                        visible: paletteWindow.page === "home"
                                        active: visible && paletteWindow.visible
                                    }
                                    Row {
                                        visible: paletteWindow.page === "home"
                                        width: parent.width
                                        spacing: 6
                                        MenuButton {
                                            width: (parent.width - 12) / 3
                                            horizontalPadding: 4
                                            text: "Maintenance"
                                            onClicked: paletteWindow.navigate("maintenance")
                                        }
                                        MenuButton {
                                            width: (parent.width - 12) / 3
                                            text: "Colors"
                                            onClicked: paletteWindow.navigate("colors")
                                        }
                                        MenuButton {
                                            width: (parent.width - 12) / 3
                                            text: "Wallpaper"
                                            onClicked: paletteWindow.navigate("wallpaper")
                                        }
                                    }
                                    WallpaperView {
                                        visible: paletteWindow.page === "wallpaper"
                                        width: parent.width
                                        active: visible && paletteWindow.visible
                                    }
                                    Maintenance {
                                        visible: paletteWindow.page === "maintenance"
                                        width: parent.width
                                        active: visible && paletteWindow.visible
                                    }
                                    ColorEditor {
                                        visible: paletteWindow.page === "colors"
                                        id: colorEditor
                                        width: parent.width
                                        onFinished: paletteWindow.dismiss()
                                        Keys.onEscapePressed: paletteWindow.dismiss()
                                    }
                                }
                            }
                        }
                    }
                }
                Chip {
                    actionable: true
                    id: clockChip
                    horizontalPadding: 5
                    ink: Theme.colors.clock
                    property bool showDate: false
                    text: Qt.formatDateTime(clock.date, showDate ? "yyyy-MM-dd HH:mm:ss" : "dddd HH:mm:ss")
                    onClicked: showDate = !showDate

                    PopupWindow {
                        id: calendarPopup
                        readonly property color weekColor: Theme.colors.warning
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        // Allow the pointer to cross between the two Wayland surfaces.
                        readonly property bool hovered: clockChip.hovered || calendarHover.hovered
                        property bool open: false
                        visible: open && !launcher.visible
                        onHoveredChanged: {
                            if (hovered && !Theme.editor) {
                                closeDelay.stop()
                                bluetoothPopup.open = false
                                cpuPopup.open = false
                                networkPopup.close()
                                clipboardPopup.open = false
                                audioPopup.open = false
                                batteryPopup.open = false
                                open = true
                            } else closeDelay.restart()
                        }
                        Timer { id: closeDelay; interval: 300; onTriggered: calendarPopup.open = false }
                        property int monthOffset: 0
                        readonly property date shownMonth: new Date(clock.date.getFullYear(),
                            clock.date.getMonth() + monthOffset, 1, 12)
                        implicitWidth: 360
                        implicitHeight: 280
                        color: "transparent"
                        onVisibleChanged: {
                            if (visible) calendarReveal.restart()
                            else monthOffset = 0
                        }
                        HoverHandler { id: calendarHover; parent: calendarPopup.contentItem; blocking: false }

                        DrawerShape {
                            id: calendarSurface
                            width: calendarPopup.width
                            height: calendarPopup.height * progress
                            property real progress: 0
                            flare: 24
                            gradientStart: -calendarPopup.anchor.rect.x
                            barWidth: panel.width
                            NumberAnimation {
                                id: calendarReveal
                                target: calendarSurface
                                property: "progress"
                                from: 0; to: 1
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                        Item {
                            x: 40
                            width: 280
                            height: Math.max(0, calendarSurface.height - 12)
                            clip: true
                            Chip {
                                y: 8
                                width: 35; height: 34
                                text: "◀"
                                actionable: true
                                Accessible.role: Accessible.Button
                                Accessible.name: "Previous month"
                                onClicked: calendarPopup.monthOffset--
                            }
                            Chip {
                                y: 8
                                anchors.right: parent.right
                                width: 35; height: 34
                                text: "▶"
                                actionable: true
                                Accessible.role: Accessible.Button
                                Accessible.name: "Next month"
                                onClicked: calendarPopup.monthOffset++
                            }
                            Text {
                                y: 14
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(calendarPopup.shownMonth, "MMMM yyyy")
                                color: Theme.colors.text
                                font.pixelSize: 18
                                font.weight: Font.DemiBold
                            }
                            Text {
                                y: 53
                                width: 35
                                horizontalAlignment: Text.AlignHCenter
                                text: "Wk"
                                color: calendarPopup.weekColor
                                font.pixelSize: 12
                            }
                            Controls.DayOfWeekRow {
                                x: 35; y: 48
                                width: 245; height: 25
                                locale: days.locale
                                padding: 0; spacing: 0
                                delegate: Text {
                                    required property string shortName
                                    text: shortName
                                    color: Theme.colors.accent
                                    font.pixelSize: 12
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            Controls.WeekNumberColumn {
                                y: 76
                                width: 35; height: days.height
                                month: days.month; year: days.year
                                locale: days.locale
                                padding: 0; spacing: 0
                                delegate: Text {
                                    required property int weekNumber
                                    text: weekNumber
                                    color: calendarPopup.weekColor
                                    font.pixelSize: 12
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            Controls.MonthGrid {
                                id: days
                                x: 35; y: 76
                                width: 245; height: 186
                                padding: 0; spacing: 0
                                locale: Qt.locale("en_GB")
                                month: calendarPopup.shownMonth.getMonth()
                                year: calendarPopup.shownMonth.getFullYear()
                                delegate: Item {
                                    required property var model
                                    readonly property bool today: calendarPopup.monthOffset === 0
                                        && model.month === days.month && model.day === clock.date.getDate()
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 28; height: 28; radius: 8
                                        color: today ? Theme.colors.accent : "transparent"
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: model.day
                                        color: today ? "#10252b" : model.month === days.month ? Theme.colors.text : "#8f9297"
                                        font.pixelSize: 14
                                        font.bold: today
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
