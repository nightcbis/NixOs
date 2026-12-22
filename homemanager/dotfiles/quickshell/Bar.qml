import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.components
import qs.widgets
import qs.settings
import qs.services

PanelWindow {
    id: barWindow
    required property var modelData
    property var previewOwner: null
    required property var launcher
    screen: modelData
    anchors { top: true; left: true; right: true }
    implicitHeight: Prefs.data.height
    color: "transparent"

    property var activeDrawer: null
    readonly property bool hoverBlocked: !!Theme.editor || !!activeDrawer?.sticky
    property var joinedDrawer: null

    PanelSurface {
        readonly property bool launching: barWindow.launcher.visible && barWindow.launcher.screen === barWindow.screen
        gapStart: launching ? (width - barWindow.launcher.outlineWidth) / 2 : (barWindow.joinedDrawer?.offsetX ?? width)
        gapWidth: launching ? barWindow.launcher.outlineWidth : (barWindow.joinedDrawer?.width ?? 0)
    }

    WidgetStrip {
        id: left
        x: 7
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        order: Prefs.data.left
        widgets: ({"Workspaces":workspaceRow,"CPU":cpuChip,"Media":media})
        Workspaces { id: workspaceRow; panel: barWindow; x: left.positions.Workspaces }
        CpuWidget { id: cpuChip; panel: barWindow; x: left.positions.CPU }
        MediaWidget { id: media; panel: barWindow; x: left.positions.Media }
    }

    Chip {
        id: titleChip
        anchors.centerIn: parent
        PopupMark { active: barWindow.launcher.showing && barWindow.launcher.screen === barWindow.screen }
        text: Hyprland.focusedWorkspace?.toplevels.values.length
            ? (Hyprland.activeToplevel?.title || "Applications") : "-"
        actionable: true
        Accessible.role: Accessible.Button
        Accessible.name: "Open application launcher"
        readonly property bool wantsLauncher: hovered && !barWindow.hoverBlocked
        onWantsLauncherChanged: {
            if (wantsLauncher && !barWindow.launcher.visible) titleDelay.restart()
            else titleDelay.stop()
        }
        Timer {
            interval: 180
            id: titleDelay
            onTriggered: if (!barWindow.launcher.visible) barWindow.launcher.toggle(barWindow.screen, titleChip)
        }
        width: Math.min(Math.max(44, implicitWidth), Math.max(0, barWindow.width - 2 * Math.max(left.x + left.width, right.width + right.anchors.rightMargin) - 22))
        visible: width > 40 && Prefs.shown("Title")
        ink: Theme.readable(Prefs.data.accents.Title || Theme.colors.text,Theme.center.backing)
    }

    WidgetStrip {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        order: Prefs.data.right
        widgets: ({Tray:trayGroup, Bluetooth:bluetoothChip, Clipboard:clipboardChip, Network:networkChip, Microphone:micChip, Volume:volumeChip, Battery:batteryChip, Settings:settingsChip, Clock:clockChip})
        Tray { id: trayGroup; panel: barWindow; x: right.positions.Tray }
        BluetoothWidget { id: bluetoothChip; panel: barWindow; x: right.positions.Bluetooth }
        ClipboardWidget { id: clipboardChip; panel: barWindow; x: right.positions.Clipboard }
        NetworkWidget { id: networkChip; panel: barWindow; x: right.positions.Network }
        MicWidget { id: micChip; panel: barWindow; x: right.positions.Microphone }
        VolumeWidget { id: volumeChip; panel: barWindow; x: right.positions.Volume }
        BatteryWidget { id: batteryChip; panel: barWindow; x: right.positions.Battery }
        SettingsWidget { id: settingsChip; panel: barWindow; x: right.positions.Settings }
        CalendarWidget { id: clockChip; panel: barWindow; x: right.positions.Clock }
    }
}
