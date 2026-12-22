import QtQuick
import Quickshell

PopupWindow {
    id: drawer
    required property var panel
    required property var trigger
    property bool sticky: false
    property bool reveal: true
    property int flare: 24
    readonly property bool showing: frame.showing
    readonly property real revealedHeight: frame.revealedHeight
    function dismiss() { frame.dismiss() }
    color: "transparent"
    visible: showing || frame.fade > 0
    contentItem.opacity: frame.fade
    contentItem.enabled: showing
    DrawerFrame { id: frame; popup: drawer }

    property bool centered: false
    readonly property real offsetX: centered
        ? Math.round(Math.max(12, Math.min(panel.width - width - 12,
            trigger.parent.x + trigger.x + (trigger.width - width) / 2)))
        : panel.width - width - 12
    anchor.window: panel
    anchor.rect.x: offsetX
    anchor.rect.y: panel.height - 1
}
