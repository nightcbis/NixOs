import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

Column {
    id: view
    required property bool active
    readonly property string directory: Quickshell.env("HOME") + "/Pictures/Wallpaper"
    readonly property var helper: ["bash", Quickshell.shellPath("scripts/wallpaper.sh")]
    property string current: ""
    property string choice: ""
    property string notice: ""
    spacing: 9

    onActiveChanged: if (active && !apply.running) {
        choice = ""
        notice = ""
        query.running = true
    }
    Process {
        id: query
        command: view.helper.concat(["current"])
        stdout: StdioCollector {
            onStreamFinished: {
                view.current = text.trim()
                if (!view.choice) view.choice = view.current
            }
        }
    }
    Process {
        id: apply
        command: view.helper.concat(["apply", view.choice])
        onExited: code => {
            if (code === 0) {
                view.current = view.choice
                view.notice = "Applied to all displays"
            } else if (code === 3) view.notice = "Rename the file without commas or #"
            else view.notice = "Could not apply wallpaper. Check Hyprpaper."
        }
    }
    FolderListModel {
        id: pictures
        folder: view.active ? "file://" + view.directory : ""
        showDirs: false
        caseSensitive: false
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        sortField: FolderListModel.Name
    }
    component Caption: Text {
        color: Theme.foreground
        font.pixelSize: 13
        textFormat: Text.PlainText
        elide: Text.ElideMiddle
    }
    Caption { text: "Wallpaper"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Rectangle {
        width: parent.width
        height: Math.round(width * 9/16)
        color: Theme.controls.field
        Image {
            id: preview
            anchors.fill: parent
            asynchronous: true
            autoTransform: true
            sourceSize.width: 720
            fillMode: Image.PreserveAspectCrop
            source: view.active && view.choice ? "file://" + encodeURI(view.choice).replace(/#/g,"%23") : ""
        }
        Caption {
            anchors.centerIn: parent
            visible: preview.status !== Image.Ready
            text: preview.status === Image.Error ? "Preview unavailable" : preview.status === Image.Loading ? "Loading…" : "Select an image"
        }
    }
    Caption {
        width: parent.width
        text: view.notice || (view.choice ? (view.choice === view.current ? "Current  ·  " : "Preview  ·  ") + view.choice.split("/").pop() : "~/Pictures/Wallpaper")
    }
    GridView {
        id: grid
        width: parent.width
        cellWidth: width/3
        cellHeight: 70
        height: Math.min(3, Math.ceil(count/3)) * cellHeight
        clip: true
        model: pictures
        delegate: Item {
            required property string filePath
            required property url fileUrl
            width: grid.cellWidth
            height: grid.cellHeight
            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: fileUrl
                asynchronous: true
                autoTransform: true
                sourceSize.width: 220
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                radius: 5
                border.width: 2
                border.color: view.choice === filePath ? Theme.colors.accent : hit.containsMouse ? Theme.secondary : "transparent"
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                enabled: !apply.running
                cursorShape: Qt.PointingHandCursor
                onClicked: { view.notice = ""; view.choice = filePath }
            }
        }
    }
    Caption {
        visible: pictures.count === 0
        text: "Add images to ~/Pictures/Wallpaper"
        color: Theme.secondary
    }
    Row {
        spacing: 6
        Chip {
            width: (view.width - 6)/2
            color: hovered ? Theme.controls.hover : Theme.controls.button
            ink: Theme.controls.text
            text: "Open folder"
            actionable: true
            onClicked: Quickshell.execDetached(["xdg-open", view.directory])
        }
        Chip {
            width: (view.width - 6)/2
            enabled: preview.status === Image.Ready && !apply.running
            opacity: enabled ? 1 : 0.5
            text: apply.running ? "Applying…" : "Apply wallpaper"
            color: hovered ? Theme.controls.primaryHover : Theme.controls.primary
            ink: Theme.controls.primaryText
            actionable: true
            onClicked: { view.notice = ""; apply.running = true }
        }
    }
}
