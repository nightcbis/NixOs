import QtQuick
import QtQuick.Controls as Controls

Flickable {
    id: scroll
    required property var drawer
    required property real bodyHeight
    x: 40
    y: 16
    width: drawer.width - 80
    height: Math.max(0, drawer.revealedHeight - 32)
    contentWidth: width
    contentHeight: bodyHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        policy: scroll.interactive ? Controls.ScrollBar.AsNeeded : Controls.ScrollBar.AlwaysOff
        width: 5
    }
    Connections {
        target: scroll.drawer
        function onShowingChanged() { if (scroll.drawer.showing) scroll.contentY = 0 }
    }
}
