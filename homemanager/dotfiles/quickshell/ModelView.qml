import QtQuick

Column {
    id: view
    spacing: 8
    component Label: Text {
        color: "#ececee"
        font.pixelSize: 13
        textFormat: Text.PlainText
    }
    Row {
        width: parent.width
        Label {
            width: parent.width - check.width
            height: check.height
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 15
            font.weight: Font.DemiBold
            text: "AI models  ·  " + ModelCatalog.count + " available"
        }
        SettingsButton {
            id: check
            text: ModelCatalog.checking ? "Checking…" : "Check updates"
            enabled: !ModelCatalog.checking && !ModelCatalog.transfer
            onClicked: ModelCatalog.refresh(true)
        }
    }
    SettingsButton {
        width: parent.width
        enabled: ModelCatalog.batchSize > 0 || (!ModelCatalog.checking && !ModelCatalog.transfer && ModelCatalog.count > 0)
        text: ModelCatalog.batchSize
            ? "Stop all  ·  " + (ModelCatalog.batchSize - ModelCatalog.pending.length) + " of " + ModelCatalog.batchSize
            : "Download all  ·  " + ModelCatalog.count
        onClicked: ModelCatalog.batchSize ? ModelCatalog.cancel() : ModelCatalog.downloadAll()
    }
    Label {
        width: parent.width
        color: "#b9babc"
        wrapMode: Text.Wrap
        text: ModelCatalog.message || "Check updates for download sizes and newer versions of installed models."
    }
    Repeater {
        model: ModelCatalog.rows
        delegate: Rectangle {
            id: entry
            required property var modelData
            readonly property bool busy: ModelCatalog.transfer === modelData.tag
            readonly property bool update: ModelCatalog.newer(modelData)
            readonly property var info: ModelCatalog.registry[modelData.tag]
            width: view.width; height: 54; radius: 9
            color: "#10ffffff"
            Column {
                anchors.left: parent.left; anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - action.width - 26
                spacing: 3
                Label {
                    width: parent.width; elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    text: entry.modelData.name
                }
                Label {
                    width: parent.width; elide: Text.ElideRight
                    font.pixelSize: 12
                    color: entry.busy ? Theme.colors.accent : "#b9babc"
                    text: entry.busy ? ModelCatalog.progress
                        : (entry.update ? "Update available" : entry.modelData.digest ? "Installed" : "Not installed")
                          + (entry.info ? "  ·  " + (entry.info.size / 1e9).toFixed(1) + " GB" : "")
                }
            }
            SettingsButton {
                id: action
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 96
                visible: entry.busy || !entry.modelData.digest || entry.update
                enabled: !ModelCatalog.checking && (!ModelCatalog.transfer || entry.busy)
                text: entry.busy ? (ModelCatalog.batchSize ? "Stop all" : "Stop") : entry.update ? "Update" : "Download"
                onClicked: entry.busy ? ModelCatalog.cancel() : ModelCatalog.download(entry.modelData.tag)
            }
        }
    }
}
