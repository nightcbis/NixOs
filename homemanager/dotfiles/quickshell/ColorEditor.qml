import QtQuick
import QtQuick.Controls as Controls

Column {
    id: editor
    signal finished()
    property string key: "edge"
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    readonly property color chosen: Theme.colors[key]
    spacing: 12
    function loadColor() {
        hue = Math.max(0, chosen.hsvHue)
        saturation = chosen.hsvSaturation
        brightness = chosen.hsvValue
        hex.text = chosen.toString().toUpperCase()
    }
    function pick() {
        const value = Qt.hsva(hue,saturation,brightness,1).toString()
        Theme.change(key, value)
        hex.text = value.toUpperCase()
    }
    Component.onCompleted: loadColor()
    component Caption: Text {
        color: "#ececee"
        font.family: "Roboto"
        font.pixelSize: 13
    }
    component Button: Rectangle {
        property alias text: caption.text
        property bool primary: false
        signal clicked()
        height: 32
        radius: 8
        color: primary ? "#bdeadc" : tap.containsMouse ? "#53565b" : "#383a40"
        opacity: enabled ? 1 : 0.5
        Caption {
            id: caption
            anchors.centerIn: parent
            color: parent.primary ? "#182925" : "#ececee"
        }
        MouseArea {
            id: tap
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: parent.clicked()
        }
    }
    Caption { text: "Shell colors"; font.pixelSize: 18; font.weight: Font.DemiBold }
    component Swatches: Grid {
        id: swatches
        required property var keys
        columns: 3
        spacing: 5
        Repeater {
            model: swatches.keys
            Rectangle {
                required property string modelData
                width: (editor.width - 10)/3
                height: 32
                radius: 7
                color: editor.key === modelData ? "#484b51" : "#303237"
                border.color: editor.key === modelData ? "#d6d6d6" : "transparent"
                Rectangle {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15; height: 15; radius: 5
                    color: Theme.colors[modelData]
                    border.color: "#50ffffff"
                }
                Caption {
                    x: 29
                    anchors.verticalCenter: parent.verticalCenter
                    text: Theme.labels[modelData]
                    font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { editor.key = modelData; editor.loadColor() }
                }
            }
        }
    }
    Swatches { keys: Object.keys(Theme.defaults).filter(k => !k.startsWith("border")) }
    Caption { text: "Hyprland window borders"; font.pixelSize: 16; font.weight: Font.DemiBold }
    Swatches { keys: ["borderStart", "borderEnd", "borderInactive"] }
    Rectangle {
        width: editor.width
        height: 5
        radius: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.colors.borderStart }
            GradientStop { position: 1; color: Theme.colors.borderEnd }
        }
    }
    Caption {
        text: Theme.saveError || Theme.borderError || (editor.key.startsWith("border") ? "Hyprland border · " : "Shell · ") + Theme.labels[editor.key]
        color: Theme.saveError || Theme.borderError ? "#ffacb7" : "#c5c6ca"
    }
    Rectangle {
        width: parent.width
        height: 112
        radius: 6
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "white" }
            GradientStop { position: 1; color: Qt.hsva(editor.hue,1,1,1) }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "black" }
            }
        }
        Rectangle {
            width: 13; height: 13; radius: 7
            x: editor.saturation * parent.width - 6
            y: (1-editor.brightness) * parent.height - 6
            color: editor.chosen
            border.width: 2
            border.color: editor.brightness > 0.75 ? "#222222" : "#ffffff"
        }
        MouseArea {
            anchors.fill: parent
            function updateColor(event) {
                editor.saturation = Math.max(0, Math.min(1, event.x/width))
                editor.brightness = Math.max(0, Math.min(1, 1-event.y/height))
                editor.pick()
            }
            onPressed: event => updateColor(event)
            onPositionChanged: event => { if (pressed) updateColor(event) }
        }
    }
    Rectangle {
        width: parent.width
        height: 15
        radius: 7
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#ff0000" }
            GradientStop { position: 1/6; color: "#ffff00" }
            GradientStop { position: 2/6; color: "#00ff00" }
            GradientStop { position: 0.5; color: "#00ffff" }
            GradientStop { position: 4/6; color: "#0000ff" }
            GradientStop { position: 5/6; color: "#ff00ff" }
            GradientStop { position: 1; color: "#ff0000" }
        }
        Rectangle {
            x: editor.hue * (parent.width - width)
            width: 7; height: parent.height
            radius: 3; color: "white"; border.color: "#444444"
        }
        MouseArea {
            anchors.fill: parent
            function updateHue(event) {
                editor.hue = Math.max(0, Math.min(1, event.x/width))
                editor.pick()
            }
            onPressed: event => updateHue(event)
            onPositionChanged: event => { if (pressed) updateHue(event) }
        }
    }
    Row {
        spacing: 8
        Rectangle { width: 34; height: 34; radius: 7; color: editor.chosen; border.color: "#70ffffff" }
        Controls.TextField {
            id: hex
            width: editor.width - 150
            height: 34
            color: acceptableInput ? "#ffffff" : "#ffacb7"
            background: Rectangle { radius: 7; color: "#151619" }
            validator: RegularExpressionValidator { regularExpression: /^#?[a-fA-F0-9]{6}$/ }
            selectByMouse: true
            Accessible.name: "Hex color"
            onTextEdited: {
                if (!acceptableInput) return
                Theme.change(editor.key, "#" + text.replace("#",""))
                editor.hue = Math.max(0, editor.chosen.hsvHue)
                editor.saturation = editor.chosen.hsvSaturation
                editor.brightness = editor.chosen.hsvValue
            }
        }
        Button {
            width: 100; text: "Reset color"
            onClicked: { Theme.change(editor.key, Theme.defaults[editor.key]); editor.loadColor() }
        }
    }
    Row {
        spacing: 6
        Button { width: 108; text: "Reset all"; onClicked: { Theme.colors = Theme.defaults; editor.loadColor() } }
        Button { width: 94; text: "Cancel"; onClicked: editor.finished() }
        Button {
            width: editor.width - 214
            text: Theme.saving ? "Saving…" : "Save"; primary: true; enabled: Theme.ready && !Theme.saving && hex.acceptableInput
            onClicked: Theme.save()
        }
    }
}
