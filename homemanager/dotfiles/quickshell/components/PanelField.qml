import QtQuick
import QtQuick.Controls.Basic as Basic
import qs.services

Basic.TextField {
    id: field
    property color outline: Theme.controls.outline
    implicitHeight: 32
    leftPadding: 9
    rightPadding: 9
    color: acceptableInput ? Theme.controls.text : Theme.controls.error
    placeholderTextColor: Theme.controls.muted
    selectionColor: Theme.controls.primary
    selectedTextColor: Theme.controls.primaryText
    background: Rectangle {
        radius: 6
        color: Theme.controls.field
        border.color: field.activeFocus ? Theme.controls.primary : field.outline
    }
}
