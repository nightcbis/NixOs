pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

PopupWindow {
    id: preview
    required property var bar
    required property var paletteColors
    required property var chip
    required property bool requested
    readonly property var workspace: chip.modelData
    readonly property var monitor: workspace?.monitor
    readonly property real desktopWidth: Math.max(1, (monitor?.width || 1600) / (monitor?.scale || 1))
    readonly property real desktopHeight: Math.max(1, (monitor?.height || 900) / (monitor?.scale || 1))
    property bool ready: false
    onRequestedChanged: {
        if (requested) {
            bar.activeDrawer = null
            bar.previewOwner = preview
            delay.restart()
        } else {
            delay.stop()
            leave.restart()
        }
    }
    Timer {
        id: delay
        interval: 220
        onTriggered: {
            if (!preview.requested) return
            Hyprland.refreshToplevels()
            preview.ready = true
        }
    }

    property string dragging: ""
    property int destination: -1
    HoverHandler {
        id: inside
        parent: preview.contentItem
        blocking: false
        onHoveredChanged: if (!hovered) leave.restart()
    }
    Timer {
        id: leave
        interval: Prefs.hoverCloseDelay
        onTriggered: if (!preview.requested && !inside.hovered && !preview.dragging) preview.ready = false
    }
    function finish(drop) {
        const address = dragging
        const target = destination
        dragging = ""
        destination = -1
        leave.restart()
        if (drop && target > 0 && target !== workspace?.id && /^0x[0-9a-f]+$/i.test(address))
            Quickshell.execDetached(["hyprctl","dispatch","hl.dsp.window.move({workspace="+target+',window="address:'+address+'",follow=false})'])
    }
    anchor.window: bar
    anchor.rect.x: Math.round(Math.max(6, Math.min(bar.width - width - 6,
        chip.mapToItem(bar.contentItem,0,0).x + (chip.width - width) / 2)))
    anchor.rect.y: bar.height + 4
    implicitWidth: 250
    implicitHeight: desktop.height + 48 + targets.height
    property real fade: ready && !!workspace && bar.previewOwner === preview ? 1 : 0
    Behavior on fade { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
    visible: fade > 0 && !!workspace
    contentItem.opacity: fade
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: preview.paletteColors.center
        border.color: preview.paletteColors.edge
        radius: 11
        Text {
            x: 10; y: 7
            width: parent.width - 20
            text: preview.dragging ? "Drop on a workspace below" : preview.chip.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: Theme.readable(Theme.colors.text,Theme.colors.center)
        }
        Rectangle {
            id: desktop
            x: 9; y: 32
            width: 232
            height: Math.round(Math.min(165, width * preview.desktopHeight / preview.desktopWidth))
            color: "#55000000"
            radius: 5
            clip: true
            Text {
                anchors.centerIn: parent
                visible: windows.count === 0
                text: "Empty workspace"
                color: Theme.readable(Theme.colors.muted,Theme.colors.center)
                font.pixelSize: 12
            }
            Repeater {
                id: windows
                // Keep captures alive while crossing the gap or dragging a window.
                model: preview.visible ? preview.workspace.toplevels : null
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property var info: modelData.lastIpcObject ?? {}
                    readonly property var handle: modelData.wayland
                    readonly property real sx: desktop.width / preview.desktopWidth
                    readonly property real sy: desktop.height / preview.desktopHeight
                    x: Math.round(((info.at?.[0] ?? 0) - (preview.monitor?.x ?? 0)) * sx)
                    y: Math.round(((info.at?.[1] ?? 0) - (preview.monitor?.y ?? 0)) * sy)
                    width: Math.max(1, Math.round((info.size?.[0] ?? preview.desktopWidth) * sx))
                    height: Math.max(1, Math.round((info.size?.[1] ?? preview.desktopHeight) * sy))
                    z: modelData.activated ? 2 : info.floating ? 1 : 0
                    color: preview.paletteColors.inactive
                    clip: true
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        horizontalAlignment: Text.AlignHCenter
                        visible: !capture.hasContent
                        text: tile.handle?.appId || tile.info.class || "Window"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 11
                        color: Theme.readable(Theme.colors.text,Theme.colors.inactive)
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: 3
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: {
                            const a = tile.info.address || tile.modelData.address
                            preview.dragging = a.startsWith("0x") ? a : "0x" + a
                        }
                        onPositionChanged: event => {
                            if (!pressed) return
                            const p = mapToItem(targets,event.x,event.y)
                            preview.destination = targets.childAt(p.x,p.y)?.number ?? -1
                        }
                        onReleased: preview.finish(true)
                        onCanceled: preview.finish(false)
                    }
                    ScreencopyView {
                        id: capture
                        anchors.fill: parent
                        captureSource: tile.handle ?? null
                        live: false
                        paintCursor: false
                        constraintSize: Qt.size(tile.width, tile.height)
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.color: tile.modelData.activated ? preview.paletteColors.focus : preview.paletteColors.edge
                    }
                }
            }
        }
        Row {
            id: targets
            x: 9
            y: desktop.y + desktop.height + 6
            width: desktop.width
            spacing: 2
            Repeater {
                model: 9
                Rectangle {
                    id: target
                    required property int index
                    readonly property int number: index + 1
                    readonly property bool current: preview.workspace?.id === number
                    width: (targets.width - 8 * targets.spacing) / 9
                    height: 26
                    radius: 5
                    color: current ? Theme.colors.focus : Theme.colors.inactive
                    border.color: Theme.colors.accent
                    border.width: !current && preview.destination === number ? 2 : mouse.containsMouse ? 1 : 0
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            preview.ready = false
                            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({workspace=" + target.number + "})"])
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: target.number
                        color: Theme.readable(target.current ? Theme.colors.focusText : Theme.colors.text, target.color.toString())
                        font.bold: true
                    }
                }
            }
        }
    }
}
