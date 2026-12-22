import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    property bool showing: false
    property real fade: showing ? 1 : 0
    Behavior on fade { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
    visible: showing || fade > 0
    contentItem.opacity: fade
    contentItem.enabled: showing
    WlrLayershell.keyboardFocus: showing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
}
