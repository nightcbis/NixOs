import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.components
import qs.services

Row {
    id: trayGroup
    spacing: 1
    required property var panel
    visible: Prefs.shown("Tray") && trayItems.count > 0
    Repeater {
        id: trayItems
        model: SystemTray.items
        Item {
            id: tray
            required property var modelData
            width: 31
            height: 28
            PopupMark { active: contextMenu.visible }
            IconImage { anchors.centerIn: parent; implicitSize: 18; source: tray.modelData.icon }
            // Electron can publish a generic Chromium tray ID. Check the
            // menu before associating such an icon with ChatGPT.
            QsMenuOpener {
                id: appMenu
                menu: tray.modelData.id.startsWith("chrome_status_icon_") && tray.modelData.hasMenu
                    ? tray.modelData.menu : null
            }
            QsMenuAnchor {
                id: contextMenu
                menu: tray.modelData.menu
                anchor.window: panel
                anchor.rect.x: tray.mapToItem(panel.contentItem, 0, 0).x
                anchor.rect.y: panel.height
            }
            function openApp() {
                const item = modelData
                const openChat = appMenu.children.values.find(e => e.text.replace(/&/g, "") === "Open ChatGPT")
                const appId = openChat ? "chatgpt" : item.id.toLowerCase().replace(/_status_icon_\d+$/, "")
                const window = ToplevelManager.toplevels.values.find(w =>
                    appId && w.appId.toLowerCase() === appId && !w.parent)
                if (window) {
                    if (window.minimized) window.minimized = false
                    window.activate()
                } else if (openChat?.enabled) {
                    openChat.triggered()
                } else if (appId === "steam") {
                    Quickshell.execDetached(["steam", "steam://open/main"])
                } else if (item.onlyMenu && item.hasMenu) {
                    contextMenu.open()
                } else {
                    item.activate()
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: event => {
                    if (event.button === Qt.MiddleButton) tray.modelData.secondaryActivate()
                    else if (event.button === Qt.RightButton) {
                        if (tray.modelData.hasMenu && !contextMenu.visible) contextMenu.open()
                    } else tray.openApp()
                }
            }
        }
    }
    Item {
        visible: trayItems.count > 0
        width: 15
        height: 28
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 18
            color: Prefs.data.accents.Tray || "#50ffffff"
        }
    }
}
