import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import qs.components
import qs.services

PanelIcon {
    required property var panel
    text: "⚙"
    id: settingsChip
    PopupMark { active: paletteWindow.showing }
    visible: Prefs.shown("Settings")
    ink: Prefs.ink("Settings")
    Rectangle {
        visible: SystemStats.sharing
        width: 7; height: 7; radius: 4
        color: "#ff515b"
        anchors.right: parent.right
        anchors.top: parent.top
        Accessible.name: "Screen recording or sharing"
    }
    hint: "Settings"
    actionable: false

    PanelDrawer {
        id: paletteWindow
        panel: settingsChip.panel
        trigger: settingsChip
        implicitWidth: 414
        implicitHeight: Math.min(panel.screen.height - Prefs.data.height - 12, settingsContent.implicitHeight + 48)
        keyboard: true
        sticky: displays.testing || Theme.saving
        flare: 18
        reveal: false
        readonly property bool fixedColors: ["colors","presets","appearance","widgets","displays"].includes(page)
        property string page: "home"
        function navigate(next) {
            if (["colors","presets"].includes(page) && !["colors","presets"].includes(next))
                Theme.colors = Theme.saved
            page = next
            settingsScroll.contentY = 0
            if (next === "colors") colorEditor.loadColor()
        }
        onShowingChanged: {
            if (showing) {
                navigate("home")
                Theme.editor = paletteWindow
            } else if (Theme.editor === paletteWindow) {
                Theme.colors = Theme.saved
                Theme.editor = null
            }
        }

        // Keep settings readable during live previews.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 23
            anchors.topMargin: 8
            anchors.bottomMargin: 7
            radius: 10
            color: paletteWindow.fixedColors ? Theme.controls.background : "transparent"
            Flickable {
                id: settingsScroll
                anchors.fill: parent
                anchors.margins: 14
                contentWidth: width
                contentHeight: settingsContent.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                Column {
                    id: settingsContent
                    width: settingsScroll.width
                    spacing: 12
                    enabled: !Theme.saving
                    component MenuButton: Chip {
                        actionable: true
                        height: 32
                        color: hovered ? "#35ffffff" : "#18ffffff"
                        ink: paletteWindow.fixedColors ? Theme.controls.text : Theme.foreground
                    }
                    Row {
                        visible: paletteWindow.page !== "home"
                        width: parent.width
                        spacing: 8
                        MenuButton {
                            id: settingsBack
                            text: "‹  Back"
                            onClicked: paletteWindow.navigate(paletteWindow.page === "presets" ? "colors"
                                : paletteWindow.page === "colors" ? "appearance" : "home")
                        }
                        MenuButton {
                            id: settingsNext
                            visible: ["appearance", "colors"].includes(paletteWindow.page)
                            width: parent.width - settingsBack.width - parent.spacing
                            text: paletteWindow.page === "appearance" ? "Colors  ›" : "Presets  ›"
                            onClicked: paletteWindow.navigate(paletteWindow.page === "appearance" ? "colors" : "presets")
                        }
                    }
                    PowerControls {
                        id: powerControls
                        width: parent.width
                        visible: paletteWindow.page === "home"
                        active: visible && paletteWindow.visible
                    }
                    Text {
                        visible: paletteWindow.page === "home"
                        text: "Settings"
                        color: Theme.foreground
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Flow {
                        visible: paletteWindow.page === "home"
                        width: parent.width
                        spacing: 6
                        MenuButton { width: (parent.width - 6) / 2; text: "Appearance"; onClicked: paletteWindow.navigate("appearance") }
                        MenuButton { width: (parent.width - 6) / 2; text: "Wallpaper"; onClicked: paletteWindow.navigate("wallpaper") }
                        MenuButton { width: (parent.width - 12) / 3; text: "Widgets"; onClicked: paletteWindow.navigate("widgets") }
                        MenuButton { width: (parent.width - 12) / 3; text: "Displays"; onClicked: paletteWindow.navigate("displays") }
                        MenuButton { width: (parent.width - 12) / 3; horizontalPadding: 4; text: "Maintenance"; onClicked: paletteWindow.navigate("maintenance") }
                    }
                    Appearance {
                        width: parent.width
                        visible: paletteWindow.page === "appearance"
                    }
                    WidgetSettings {
                        width: parent.width
                        visible: paletteWindow.page === "widgets"
                    }
                    Displays {
                        width: parent.width
                        visible: paletteWindow.page === "displays"
                        id: displays
                        active: visible && Theme.editor === paletteWindow
                        onCloseSettings: paletteWindow.dismiss()
                    }
                    Presets {
                        active: visible && paletteWindow.showing
                        width: parent.width
                        visible: paletteWindow.page === "presets"
                    }
                    WallpaperView {
                        visible: paletteWindow.page === "wallpaper"
                        width: parent.width
                        active: visible && paletteWindow.visible
                    }
                    Maintenance {
                        visible: paletteWindow.page === "maintenance"
                        width: parent.width
                        active: visible && paletteWindow.visible
                    }
                    ColorEditor {
                        visible: paletteWindow.page === "colors"
                        id: colorEditor
                        width: parent.width
                        onFinished: paletteWindow.dismiss()
                        Keys.onEscapePressed: paletteWindow.dismiss()
                    }
                }
            }
        }
    }
}
