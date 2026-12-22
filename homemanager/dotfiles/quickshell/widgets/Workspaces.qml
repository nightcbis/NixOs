import QtQuick
import Quickshell.Hyprland
import qs.components
import qs.services

Row {
    id: workspaceRow
    visible: Prefs.shown("Workspaces")
    required property var panel
    RenameWorkspace { id: renameDialog; screen: panel.screen }
    spacing: 3
    Repeater {
        model: Hyprland.workspaces
        WorkspaceButton {
            id: workspaceChip
            onRename: renameDialog.edit(modelData)

            PopupMark {
                active: workspacePreview.visible || (renameDialog.showing && renameDialog.number === workspaceChip.modelData.id)
            }
            WorkspacePreview {
                id: workspacePreview
                bar: panel
                chip: workspaceChip
                paletteColors: Theme.colors
                requested: workspaceChip.hovered && !renameDialog.visible && !panel.launcher.visible && !panel.hoverBlocked
            }
        }
    }
}
