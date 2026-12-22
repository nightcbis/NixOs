import QtQuick
import Quickshell
import qs.services

Rectangle {
    id: chip
    property alias text: label.text
    property alias ink: label.color
    property string hint
    readonly property bool hovered: mouse.containsMouse
    property var command: []
    property bool selected: false
    property bool audioControls: false
    signal clicked()
    signal volumeStep(real delta)
    property int horizontalPadding: 9
    implicitWidth: label.implicitWidth + 2 * horizontalPadding
    implicitHeight: 28
    radius: 8
    property bool actionable: command.length > 0
    color: selected ? Theme.colors.focus : mouse.containsMouse && actionable ? "#20ffffff" : "transparent"
    Behavior on color { ColorAnimation { duration: 130 } }
    Text {
        id: label
        anchors.fill: parent
        anchors.margins: 3
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: chip.selected ? Theme.selectedText : Theme.foreground
        font.family: "Roboto"
        font.pixelSize: 13
        font.weight: Font.Medium
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: chip.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onWheel: event => {
            event.accepted = chip.audioControls
            if (event.accepted) chip.volumeStep(event.angleDelta.y / 120)
        }
        onClicked: {
            if (chip.command.length) Quickshell.execDetached(chip.command)
            chip.clicked()
        }
    }
}
