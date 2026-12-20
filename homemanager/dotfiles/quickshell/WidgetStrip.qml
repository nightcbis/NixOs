import QtQuick

// Use the configured order without destroying running widgets and popups.
Item {
    id: strip
    required property var order
    required property var widgets
    property int spacing: 2
    readonly property var positions: {
        const result = {}
        let offset = 0
        for (const key of order) {
            const item = widgets[key]
            result[key] = offset
            if (item && item.visible && item.width > 0) offset += item.width + spacing
        }
        result.end = Math.max(0,offset-spacing)
        return result
    }
    implicitWidth: positions.end
    implicitHeight: 28
}
