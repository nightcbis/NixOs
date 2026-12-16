import QtQuick

Rectangle {
    anchors.fill: parent
    radius: 12
    border.color: "#24d3faff"
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#ed142632" }
        GradientStop { position: 0.5; color: "#ed121b26" }
        GradientStop { position: 1; color: "#ed112a2c" }
    }
}
