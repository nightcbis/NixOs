import QtQuick
import qs.services

Rectangle {
    id: surface
    anchors.fill: parent
    property real gapStart: width
    property real gapWidth: 0
    readonly property int curve: Math.min(Prefs.data.radius,height/2)
    bottomLeftRadius: curve
    bottomRightRadius: curve

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Theme.edge.color }
        GradientStop { position: 0.24; color: Theme.middle.color }
        GradientStop { position: 0.5; color: Theme.center.color }
        GradientStop { position: 0.76; color: Theme.middle.color }
        GradientStop { position: 1; color: Theme.edge.color }
    }

    // Only the lower edge is visible. Leave it open where a drawer joins.
    Rectangle {
        anchors.bottom: parent.bottom
        x: surface.curve
        width: Math.max(0, Math.min(surface.gapStart, surface.width - surface.curve) - surface.curve)
        height: 1
        color: Theme.divider
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.rightMargin: surface.curve
        width: Math.max(0, surface.width - surface.curve - surface.gapStart - surface.gapWidth)
        height: 1
        color: Theme.divider
    }
}
