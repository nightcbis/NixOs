import QtQuick
import QtQuick.Shapes
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.components
import qs.services

FadingPanel {
    id: launcher
    readonly property real outlineWidth: outline.width
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    color: "transparent"
    readonly property int barBottom: Prefs.data.height

    // Keep the title and results on one input surface, including during reveal.
    property real triggerWidth: 0
    property bool inside: true
    readonly property bool tracking: showing && triggerWidth > 0
    mask: Region {
        y: launcher.barBottom
        width: launcher.width
        height: Math.max(0, launcher.height - launcher.barBottom)
        Region {
            x: (launcher.width - launcher.triggerWidth) / 2
            width: launcher.triggerWidth
            height: launcher.barBottom
        }
    }
    function track(x, y) {
        const halfWidth = (y < barBottom ? triggerWidth : drawer.width) / 2
        inside = y >= 0 && y < barBottom + drawer.fullHeight && Math.abs(x - width / 2) <= halfWidth
    }
    Item {
        anchors.fill: parent
        z: 10
        HoverHandler {
            enabled: launcher.tracking
            blocking: false
            onPointChanged: {
                launcher.track(point.position.x, point.position.y)
                if (idleCheck.running) idleCheck.restart()
            }
            onHoveredChanged: if (!hovered) launcher.inside = false
        }
    }
    // A compositor warp can skip Wayland motion and leave events.
    Process {
        id: cursorCheck
        command: ["hyprctl", "-j", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!launcher.tracking || !text.trim()) return
                const monitor = Hyprland.monitorFor(launcher.screen)
                if (!monitor) return
                try {
                    const pos = JSON.parse(text)
                    launcher.track(pos.x - monitor.x, pos.y - monitor.y)
                } catch (e) { /* Keep the last hover event. */ }
            }
        }
    }
    Connections {
        target: Hyprland
        enabled: launcher.tracking
        function onRawEvent(event) {
            if (["focusedmon", "workspace", "moveworkspace"].includes(event.name)) warpCheck.restart()
        }
    }
    Timer {
        id: warpCheck
        interval: 50
        onTriggered: if (launcher.tracking && !cursorCheck.running) cursorCheck.running = true
    }
    // Check an idle pointer occasionally for silent compositor warps.
    Timer {
        id: idleCheck
        running: launcher.tracking && launcher.inside
        interval: 1000
        repeat: true
        onTriggered: if (!cursorCheck.running) cursorCheck.running = true
    }
    Timer {
        interval: Prefs.hoverCloseDelay
        running: launcher.tracking && !launcher.inside
        onTriggered: launcher.showing = false
    }

    function toggle(output, source = null) {
        if (showing) {
            showing = false
            return
        }
        triggerWidth = source?.width ?? 0
        inside = true
        screen = output
        search.clear()
        results.currentIndex = 0
        results.positionViewAtBeginning()
        showing = true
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

    readonly property int recentLimit: 8
    readonly property var pinnedIds: Prefs.data.launcherPins ?? []

    function togglePin(id) {
        const pins = pinnedIds.includes(id) ? pinnedIds.filter(key => key !== id) : pinnedIds.concat([id])
        Prefs.set("launcherPins", pins)
        search.forceActiveFocus()
    }

    function launch(app) {
        if (!app) return
        showing = false
        app.execute()
        const ids = [app.id, ...recentIds.filter(id => id !== app.id)]
        // Keep pinned launches in chronological order for later unpinning.
        let unpinned = 0
        historyFile.setText(ids.filter(id => pinnedIds.includes(id) || ++unpinned <= recentLimit).join("\n"))
    }

    readonly property string query: search.text.trim().toLowerCase()
    readonly property var apps: DesktopEntries.applications.values.slice()
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var matches: {
        if (!query) {
            const byId = new Map(apps.map(app => [app.id, app]))
            const pinned = pinnedIds.map(id => byId.get(id)).filter(Boolean)
            const recent = recentIds.filter(id => !pinnedIds.includes(id))
                .map(id => byId.get(id)).filter(Boolean).slice(0, recentLimit)
            return pinned.concat(recent)
        }
        const first = [], rest = []
        for (const app of apps) {
            const name = app.name.toLowerCase()
            if (name.startsWith(query)) first.push(app)
            else if (name.includes(query) || app.genericName.toLowerCase().includes(query)
                     || app.keywords.some(k => k.toLowerCase().includes(query))) rest.push(app)
        }
        return first.concat(rest)
    }

    MouseArea { anchors.fill: parent; onClicked: launcher.showing = false }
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
            color: Theme.centerText
            font.pixelSize: 19
            clip: true
            focus: true
            selectByMouse: true
            Text {
                visible: !search.text && !search.preeditText
                text: "Search applications…"
                color: Theme.centerMuted
                font: search.font
            }
            onTextChanged: {
                results.currentIndex = 0
                results.positionViewAtBeginning()
            }
            Keys.onEscapePressed: launcher.showing = false
            Keys.onDownPressed: results.incrementCurrentIndex()
            Keys.onUpPressed: results.decrementCurrentIndex()
            onAccepted: launcher.launch(launcher.matches[results.currentIndex])
        }
        Rectangle {
            y: 62
            width: parent.width
            height: 1
            color: Theme.divider
        }
        ListView {
            id: results
            anchors { fill: parent; margins: 10; topMargin: 70 }
            clip: true
            model: launcher.matches
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar {
                id: scroll
                policy: results.contentHeight > results.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
            }
            keyNavigationWraps: true
            highlightMoveDuration: 80
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool pinned: launcher.pinnedIds.includes(modelData.id)
                width: results.width - (scroll.visible ? scroll.width + 3 : 0)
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
                    color: Theme.centerText
                    font.pixelSize: 18
                }
                Text {
                    anchors { left: parent.left; leftMargin: 54; right: pin.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 15
                    color: Theme.centerText
                }
                MouseArea {
                    id: mouse
                    anchors { left: parent.left; right: pin.left; top: parent.top; bottom: parent.bottom }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: launcher.launch(row.modelData)
                }
                Rectangle {
                    id: pin
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                    width: 38; height: 38; radius: 8
                    color: pinMouse.containsMouse ? "#25ffffff" : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: (row.pinned ? "Unpin " : "Pin ") + row.modelData.name
                    Accessible.onPressAction: launcher.togglePin(row.modelData.id)
                    Shape {
                        anchors.centerIn: parent
                        width: 20; height: 20
                        rotation: row.pinned ? 0 : 35
                        opacity: row.pinned || pinMouse.containsMouse ? 1 : 0.65
                        ShapePath {
                            strokeWidth: 1.6
                            strokeColor: row.pinned ? Theme.readable(Theme.colors.accent, Theme.center.backing) : Theme.centerText
                            fillColor: row.pinned ? strokeColor : "transparent"
                            joinStyle: ShapePath.RoundJoin
                            capStyle: ShapePath.RoundCap
                            PathSvg { path: "M5 2 H15 L13 5 V9 L16 12 V13 H4 V12 L7 9 V5 Z M10 13 V19" }
                        }
                    }
                    MouseArea {
                        id: pinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcher.togglePin(row.modelData.id)
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: results.count === 0
            text: launcher.query ? "No applications found" : "No recent apps yet. Type to search."
            color: Theme.centerMuted
        }
    }
}
