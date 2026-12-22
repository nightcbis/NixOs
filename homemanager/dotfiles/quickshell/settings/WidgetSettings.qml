import QtQuick
import qs.services
import qs.components

Column {
    id: view
    spacing: 6
    Text { text: "Widgets"; color: Theme.controls.text; font.pixelSize: 17; font.weight: Font.DemiBold }
    Text { text: "Toggle visibility, move within a group or set a hex accent."; color: Theme.controls.hint; font.pixelSize: 12 }
    Repeater {
        model: ["left","center","right"]
        Column {
            id: group
            required property string modelData
            width: view.width
            spacing: 4
            Text { text: group.modelData === "left" ? "Left" : group.modelData === "center" ? "Center" : "Right"; color: Theme.controls.muted }
            Repeater {
                model: Prefs.data[group.modelData]
                Row {
                    id: entry
                    required property string modelData
                    required property int index
                    spacing: 4
                    SettingsButton {
                        width: 110
                        text: (Prefs.shown(entry.modelData) ? "✓  " : "–  ") + entry.modelData
                        enabled: entry.modelData !== "Settings"
                        onClicked: {
                            const name = entry.modelData
                            Prefs.set("hidden", Prefs.shown(name) ? Prefs.data.hidden.concat([name]) : Prefs.data.hidden.filter(n => n !== name))
                        }
                    }
                    SettingsButton { text: "↑"; width: 32; enabled: entry.index > 0; onClicked: Prefs.move(group.modelData,entry.index,-1) }
                    SettingsButton { text: "↓"; width: 32; enabled: entry.index < Prefs.data[group.modelData].length-1; onClicked: Prefs.move(group.modelData,entry.index,1) }
                    PanelField {
                        width: 100; height: 30
                        outline: Prefs.data.accents[entry.modelData] || Theme.controls.outline
                        placeholderText: "Default"
                        text: Prefs.data.accents[entry.modelData] || ""
                        validator: RegularExpressionValidator { regularExpression: /^(#?[0-9a-fA-F]{6})?$/ }
                        onEditingFinished: if (acceptableInput) Prefs.update("accents",entry.modelData,text ? "#" + text.replace("#","") : "")
                    }
                    SettingsButton { width: 34; text: "↺"; onClicked: Prefs.update("accents",entry.modelData,"") }
                }
            }
        }
    }
    SettingsButton {
        width: parent.width; text: "Reset widgets"
        onClicked: { for (const key of ["left","right","hidden","accents"]) Prefs.set(key,Prefs.defaults[key]) }
    }
}
