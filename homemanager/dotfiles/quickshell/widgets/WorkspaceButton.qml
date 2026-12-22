pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import qs.services

Rectangle {
    id: button
    required property var modelData
    signal rename()
    readonly property bool hovered: mouse.containsMouse
    readonly property string title: Prefs.data.names[modelData.id] || modelData.name || ""
    readonly property string text: String(modelData.id) + (title && title !== String(modelData.id) ? " - " + title : "")
    visible: modelData.id > 0
    width: contents.width + 16
    height: 28
    radius: 8
    color: modelData.focused ? Theme.colors.focus : modelData.active ? Theme.visibleWorkspace : hovered ? Theme.hover : Theme.colors.inactive
    border.width: hovered ? 1 : 0
    border.color: Theme.colors.text
    Behavior on color { ColorAnimation { duration: 130 } }
    Row {
        id: contents
        anchors.centerIn: parent
        spacing: 4
        Text {
            text: button.text
            textFormat: Text.PlainText
            width: Math.min(115,implicitWidth)
            elide: Text.ElideRight
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.readable(Prefs.data.accents.Workspaces || (button.modelData.focused ? Theme.colors.focusText : Theme.colors.text),button.color.toString())
        }
        Repeater {
            model: Prefs.data.icons ? button.modelData.toplevels.values.slice(0,3) : []
            IconImage {
                required property var modelData
                implicitSize: 15
                readonly property string app: modelData.wayland?.appId || modelData.lastIpcObject?.class || ""
                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon || app,"application-x-executable")
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => event.button === Qt.RightButton ? button.rename() : button.modelData.activate()
        onWheel: event => {
            const list = Hyprland.workspaces.values.filter(w=>w.id>0).sort((a,b)=>a.id-b.id)
            const index = list.findIndex(w=>w.focused)
            if (list.length && event.angleDelta.y) list[(index + list.length + (event.angleDelta.y>0 ? -1 : 1))%list.length].activate()
        }
    }
}
