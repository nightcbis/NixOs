import QtQuick
import QtQuick.Controls.Basic as Basic
import qs.services

Basic.Switch {
    id: toggle
    padding: 4
    indicator: Rectangle {
        implicitWidth: 36
        implicitHeight: 20
        x: toggle.leftPadding
        y: (toggle.height - height) / 2
        radius: 10
        color: toggle.checked ? Theme.controls.primary : Theme.controls.outline
        border.color: toggle.visualFocus ? Theme.controls.text : "transparent"
        Rectangle {
            x: 3 + toggle.visualPosition * (parent.width - width - 6)
            y: 3
            width: 14
            height: 14
            radius: 7
            color: toggle.checked ? Theme.controls.primaryText : Theme.controls.text
        }
    }
}
