import QtQuick
import qs.services

Item {
    id: frame
    required property var popup
    readonly property var panel: popup.panel
    readonly property var trigger: popup.trigger
    readonly property bool showing: panel.activeDrawer === popup
    readonly property real revealedHeight: surface.height
    property real fade: showing ? 1 : 0
    Behavior on fade { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
    anchors.fill: parent

    function dismiss() {
        if (panel.activeDrawer === popup) panel.activeDrawer = null
    }

    // Retry an entry that occurred during another drawer's close delay.
    // Leaving the icon cancels the request, so explicit dismissals stay closed.
    property bool pendingHover: false
    function openWhenReady() {
        if (!pendingHover || !trigger.hovered || !trigger.visible || panel.hoverBlocked) return
        pendingHover = false
        if (!panel.launcher.visible) panel.activeDrawer = popup
    }
    Connections {
        target: frame.trigger
        function onVisibleChanged() {
            if (!frame.trigger.visible) {
                frame.pendingHover = false
                frame.dismiss()
            }
        }
        function onHoveredChanged() {
            frame.pendingHover = frame.trigger.hovered && !frame.showing
            frame.openWhenReady()
        }
    }
    Connections {
        target: frame.panel
        function onHoverBlockedChanged() {
            if (frame.pendingHover && !frame.panel.hoverBlocked) Qt.callLater(frame.openWhenReady)
        }
    }

    Connections {
        target: frame.panel.launcher
        function onVisibleChanged() { if (frame.panel.launcher.visible) frame.dismiss() }
    }
    Connections {
        target: Theme
        function onEditorChanged() { if (Theme.editor && Theme.editor !== frame.popup) frame.dismiss() }
    }
    HoverHandler { id: hover; parent: frame.popup.contentItem; blocking: false }
    Timer {
        interval: Prefs.hoverCloseDelay
        running: frame.showing && !frame.trigger.hovered && !hover.hovered && !frame.popup.sticky
        onTriggered: frame.dismiss()
    }

    // Keep the bar's border open until the departing drawer finishes fading.
    onShowingChanged: {
        if (showing) {
            panel.previewOwner = null
            panel.joinedDrawer = popup
        }
    }
    onFadeChanged: if (!fade && panel.joinedDrawer === popup) panel.joinedDrawer = null

    DrawerShape {
        id: surface
        width: frame.width
        height: frame.height * progress
        flare: frame.popup.flare
        gradientStart: -frame.popup.offsetX
        barWidth: frame.panel.width
        property real progress: frame.popup.visible || !frame.popup.reveal ? 1 : 0
        Behavior on progress {
            enabled: frame.popup.visible && frame.popup.reveal
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
    }
}
