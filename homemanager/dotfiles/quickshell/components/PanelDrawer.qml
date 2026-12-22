import QtQuick
import Quickshell
import Quickshell.Wayland

// Text input needs a layer surface with on-demand keyboard focus.
PanelWindow {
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

    property bool keyboard: false
    readonly property real offsetX: panel.width - width - margins.right
    screen: panel.screen
    anchors { top: true; right: true }
    margins { top: panel.height - 1; right: 12 }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: showing && keyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
}
