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
    readonly property int barMargin: 5
    readonly property int barHeight: 36
    // Continue the taskbar gradient in screen coordinates across the join.
    component JoinedGradient: LinearGradient {
        required property real start
        required property real span
        x1: start
        x2: start + span
        y1: 0
        y2: 0
        GradientStop { position: 0; color: "#142632" }
        GradientStop { position: 0.5; color: "#121b26" }
        GradientStop { position: 1; color: "#112a2c" }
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
            strokeColor: "#24d3faff"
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
        readonly property int barBottom: root.barMargin + root.barHeight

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
            color: "#40050b10"
        }
        DrawerShape {
            id: outline
            flare: Math.min(24, drawer.x - root.barMargin, drawer.height / 2)
            x: drawer.x - flare
            y: drawer.y - 1
            width: drawer.width + 2 * flare
            height: drawer.height
            gradientStart: root.barMargin - x
            barWidth: launcher.width - 2 * root.barMargin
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
                    color: "#a6bcc6"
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
                color: "#24d3faff"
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
                    color: ListView.isCurrentItem ? "#334dd7ca" : mouse.containsMouse ? "#20ffffff" : "transparent"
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
                        color: "#93ded7"
                        font.pixelSize: 18
                    }
                    Text {
                        anchors { left: parent.left; leftMargin: 54; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 15
                        color: "#e4edf2"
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
                color: "#a6bcc6"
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
            margins { top: root.barMargin; left: root.barMargin; right: root.barMargin }
            implicitHeight: root.barHeight
            color: "transparent"

            PanelSurface { visible: !joinedBar.visible }
            // Draw the same gradient and leave a gap in the stroke for the drawer.
            Shape {
                id: joinedBar
                anchors.fill: parent
                readonly property bool launching: launcher.visible && launcher.screen === panel.screen
                visible: launching || calendarPopup.visible
                preferredRendererType: Shape.CurveRenderer
                readonly property real gapLeft: launching ? (width - outline.width) / 2 : calendarPopup.anchor.rect.x
                readonly property real gapRight: gapLeft + (launching ? outline.width : calendarPopup.width)
                readonly property real bottomEdge: height - 0.5
                readonly property real rightEdge: width - 0.5
                ShapePath {
                    strokeWidth: 1
                    strokeColor: "#24d3faff"
                    fillGradient: JoinedGradient { start: 0; span: joinedBar.width }
                    startX: joinedBar.gapLeft
                    startY: joinedBar.bottomEdge
                    PathLine { x: 12; y: joinedBar.bottomEdge }
                    PathQuad { controlX: 0.5; controlY: joinedBar.bottomEdge; x: 0.5; y: joinedBar.height - 12 }
                    PathLine { x: 0.5; y: 12 }
                    PathQuad { controlX: 0.5; controlY: 0.5; x: 12; y: 0.5 }
                    PathLine { x: joinedBar.width - 12; y: 0.5 }
                    PathQuad { controlX: joinedBar.rightEdge; controlY: 0.5; x: joinedBar.rightEdge; y: 12 }
                    PathLine { x: joinedBar.rightEdge; y: joinedBar.height - 12 }
                    PathQuad { controlX: joinedBar.rightEdge; controlY: joinedBar.bottomEdge; x: joinedBar.width - 12; y: joinedBar.bottomEdge }
                    PathLine { x: joinedBar.gapRight; y: joinedBar.bottomEdge }
                }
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
                        color: modelData.focused ? "#94e2d5"
                             : modelData.active ? "#426889"
                             : hovered ? "#354858" : "#263746"
                        ink: modelData.focused ? "#10252b" : "#edf5fa"
                        border.width: hovered ? 1 : 0
                        border.color: "#80e4edf2"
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
                onClicked: launcher.toggle(panel.screen)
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
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: event => {
                                if (event.button === Qt.MiddleButton) tray.modelData.secondaryActivate()
                                else if (event.button === Qt.RightButton || tray.modelData.onlyMenu)
                                    tray.modelData.display(panel, tray.mapToItem(panel.contentItem, 0, 0).x, panel.height)
                                else tray.modelData.activate()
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
                    readonly property var audio: root.sink?.audio
                    width: !audio || audio.muted ? root.iconWidth : implicitWidth
                    text: !audio || audio.muted ? "" : "  " + Math.round(audio.volume * 100) + "%"
                    command: ["pavucontrol"]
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
                                color: "#e4edf2"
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
                                        color: today ? "#10252b" : model.month === days.month ? "#e4edf2" : "#748b97"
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
