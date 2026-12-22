import QtQuick
import QtQuick.Controls.Basic as Basic
import qs.services

Basic.Slider {
    id: slider
    property color accent: Theme.controls.primary
    padding: 6
    implicitHeight: 30
    background: Rectangle {
        x: slider.leftPadding
        y: Math.round((slider.height - height) / 2)
        width: slider.availableWidth
        height: 4
        radius: 2
        color: Theme.controls.outline
        Rectangle {
            width: parent.width * slider.visualPosition
            height: parent.height
            radius: parent.radius
            color: slider.accent
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        implicitWidth: 14
        implicitHeight: 14
        radius: 7
        color: slider.pressed ? slider.accent : Theme.controls.text
        border.width: slider.visualFocus ? 2 : 1
        border.color: slider.visualFocus ? slider.accent : Theme.controls.button
    }
}
