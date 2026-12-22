import QtQuick
import qs.services

// Follow the popup across the gap between Wayland surfaces without taking input.
Rectangle {
    required property bool active
    anchors.fill: parent
    radius: 8
    color: Theme.divider
    opacity: active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 130 } }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: Math.min(24, parent.width * 0.6)
        height: 2
        radius: 1
        color: Theme.ink(Theme.colors.accent)
    }
}
