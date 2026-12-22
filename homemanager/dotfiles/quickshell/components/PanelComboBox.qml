import QtQuick
import QtQuick.Controls.Basic as Basic
import qs.services

Basic.ComboBox {
    id: combo
    implicitHeight: 32
    leftPadding: 10
    rightPadding: 24
    palette.window: Theme.controls.background
    palette.windowText: Theme.controls.text
    palette.text: Theme.controls.text
    palette.buttonText: Theme.controls.text
    palette.button: Theme.controls.button
    palette.base: Theme.controls.field
    palette.highlight: Theme.controls.primary
    palette.highlightedText: Theme.controls.primaryText
    background: Rectangle {
        radius: 6
        color: combo.hovered ? Theme.controls.hover : Theme.controls.button
        border.color: combo.visualFocus || combo.down ? Theme.controls.primary : Theme.controls.outline
    }
    indicator: Text {
        x: combo.width - width - 9
        anchors.verticalCenter: parent.verticalCenter
        text: "▾"
        color: Theme.controls.text
    }
    delegate: Basic.ItemDelegate {
        required property int index
        width: combo.width
        text: combo.textAt(index)
        highlighted: index === combo.highlightedIndex
        contentItem: Text {
            text: parent.text
            color: parent.highlighted ? Theme.controls.primaryText : Theme.controls.text
            elide: Text.ElideRight
        }
        background: Rectangle {
            color: parent.highlighted ? Theme.controls.primary : Theme.controls.background
        }
    }
}
