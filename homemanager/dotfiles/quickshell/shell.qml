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
        GradientStop { position: 0; color: "#505258" }
        GradientStop { position: 0.24; color: "#333539" }
        GradientStop { position: 0.5; color: "#242528" }
        GradientStop { position: 0.76; color: "#333539" }
        GradientStop { position: 1; color: "#505258" }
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
                    color: "#b9babc"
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
                        color: "#ececee"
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
                color: "#b9babc"
            }
        }
    }

    property string cpu
    property var status: ["Disconnected", "Off", "", ""]
    // Keep the same player available for Resume, even with multiple paused apps.
    readonly property var playing: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var lastPlaying: null
    onPlayingChanged: if (playing) lastPlaying = playing
    readonly property var player: playing ?? (lastPlaying?.playbackState === MprisPlaybackState.Paused
        ? lastPlaying : Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Paused) ?? null)

    readonly property int iconWidth: 30
    component PanelIcon: Chip {
        width: root.iconWidth
        Accessible.name: hint
        Accessible.role: Accessible.Button
        opacity: enabled ? 1 : 0.4
    }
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
        stdout: SplitParser { onRead: data => root.cpu = data }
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
                    : audioPopup.visible ? audioPopup.anchor.rect.x
                    : calendarPopup.visible ? calendarPopup.anchor.rect.x : width
                gapWidth: launching ? outline.width : audioPopup.visible ? audioPopup.width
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
                        color: modelData.focused ? "#d6d6d6"
                             : modelData.active ? "#64676c"
                             : hovered ? "#53565b" : "#414347"
                        ink: modelData.focused ? "#202020" : "#fafafa"
                        border.width: hovered ? 1 : 0
                        border.color: "#80ececee"
                        onClicked: modelData.activate()
                    }
                }
                Chip { text: "  " + root.cpu; command: ["tmog"] }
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
                    if (hovered && !launcher.visible) titleDelay.restart()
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
                spacing: 2
                Repeater {
                    model: SystemTray.items
                    Item {
                        id: tray
                        required property var modelData
                        width: root.iconWidth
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
                PanelIcon {
                    text: hint === "Off" ? "󰂲" : hint === "On" ? "󰂯" : "󰂱"
                    hint: root.status[1]
                    command: ["blueman-manager"]
                }
                PanelIcon { text: ""; hint: "Clipboard"; command: ["nwg-clipman"] }
                PanelIcon {
                    hint: root.status[0]
                    text: hint.startsWith("wifi") ? "󰤢" : hint.startsWith("ethernet") ? "󰈀" : "󰤠"
                    command: ["nm-connection-editor"]
                }
                Chip {
                    id: volumeChip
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
                            if (hovered) {
                                audioDelay.stop()
                                calendarPopup.open = false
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
                                    color: "#ececee"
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
                                    color: "#f2c982"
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
                                        color: "#ececee"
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
                    visible: !!root.status[2]
                    readonly property int level: Number(root.status[2])
                    text: (root.status[3] === "Charging" ? "" : "") + "  " + level + "%"
                    hint: root.status[3]
                    ink: level <= 15 ? "#ff8899" : level <= 30 ? "#ffcc66" : "#eeeeee"
                }
                Chip {
                    actionable: true
                    id: clockChip
                    ink: "#ffffff"
                    property bool showDate: false
                    text: Qt.formatDateTime(clock.date, showDate ? "yyyy-MM-dd HH:mm:ss" : "dddd HH:mm:ss")
                    onClicked: showDate = !showDate

                    PopupWindow {
                        id: calendarPopup
                        readonly property color weekColor: "#f2c982"
                        anchor.window: panel
                        anchor.rect.x: panel.width - width - 12
                        anchor.rect.y: panel.height - 1
                        // Allow the pointer to cross between the two Wayland surfaces.
                        readonly property bool hovered: clockChip.hovered || calendarHover.hovered
                        property bool open: false
                        visible: open && !launcher.visible
                        onHoveredChanged: {
                            if (hovered) {
                                closeDelay.stop()
                                audioPopup.open = false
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
                                color: "#ececee"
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
                                    color: "#94e2d5"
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
                                        color: today ? "#94e2d5" : "transparent"
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: model.day
                                        color: today ? "#10252b" : model.month === days.month ? "#ececee" : "#8f9297"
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
