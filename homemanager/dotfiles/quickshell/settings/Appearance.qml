import QtQuick
import qs.services
import qs.components

Column {
    id: page
    width: parent.width
    spacing: 8
    component Caption: Text {
        color: Theme.controls.text
        font.pixelSize: 13
    }
    component Adjust: Row {
        required property string title
        required property string field
        required property int minimum
        required property int maximum
        required property string unit
        width: page.width
        Caption { width: 106; anchors.verticalCenter: parent.verticalCenter; text: parent.title }
        PanelSlider {
            width: parent.width - 166
            from: parent.minimum; to: parent.maximum; stepSize: 1
            value: Prefs.data[parent.field]
            onMoved: Prefs.set(parent.field, Math.round(value), true)
            onPressedChanged: if (!pressed) Prefs.saveLayout()
        }
        Caption { width: 60; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: Prefs.data[parent.field] + parent.unit }
    }
    Caption { text: "Bar appearance"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Adjust { title: "Height"; field: "height"; minimum: 30; maximum: 60; unit: " px" }
    Adjust { title: "Opacity"; field: "opacity"; minimum: 50; maximum: 100; unit: "%" }
    Adjust { title: "Corner radius"; field: "radius"; minimum: 0; maximum: 18; unit: " px" }
    Repeater {
        model: [{field:"contrast",title:"Automatic text contrast"},{field:"icons",title:"Workspace app icons"}]
        Row {
            required property var modelData
            width: page.width
            Caption { width: parent.width-toggle.width; text: modelData.title; anchors.verticalCenter: parent.verticalCenter }
            PanelSwitch { id: toggle; checked: Prefs.data[modelData.field]; onToggled: Prefs.set(modelData.field,checked) }
        }
    }
    Caption {
        width: parent.width
        wrapMode: Text.Wrap
        visible: Prefs.data.contrast && Math.max(Theme.edge.opacity, Theme.middle.opacity,
            Theme.center.opacity) > Prefs.data.opacity / 100 + 0.001
        color: Theme.controls.hint
        text: "Automatic contrast increases opacity where text would be hard to read."
    }
    SettingsButton {
        width: parent.width; text: "Reset appearance"
        onClicked: { for (const k of ["height","opacity","radius","contrast","icons"]) Prefs.set(k,Prefs.defaults[k]) }
    }
}
