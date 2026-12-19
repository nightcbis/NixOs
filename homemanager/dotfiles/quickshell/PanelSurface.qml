import QtQuick

Rectangle {
    id: surface
    anchors.fill: parent
    property real gapStart: width
    property real gapWidth: 0
    readonly property int curve: 10
    bottomLeftRadius: curve
    bottomRightRadius: curve

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#505258" }
        GradientStop { position: 0.24; color: "#333539" }
        GradientStop { position: 0.5; color: "#242528" }
        GradientStop { position: 0.76; color: "#333539" }
        GradientStop { position: 1; color: "#505258" }
    }

    // Only the lower edge is visible. Leave it open where a drawer joins.
    Rectangle {
        anchors.bottom: parent.bottom
        x: surface.curve
        width: Math.max(0, Math.min(surface.gapStart, surface.width - surface.curve) - surface.curve)
        height: 1
        color: "#24ffffff"
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.rightMargin: surface.curve
        width: Math.max(0, surface.width - surface.curve - surface.gapStart - surface.gapWidth)
        height: 1
        color: "#24ffffff"
    }
}
