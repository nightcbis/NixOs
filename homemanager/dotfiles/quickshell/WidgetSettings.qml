import QtQuick
import QtQuick.Controls as Controls

Column {
    id: view
    spacing: 6
    Text { text: "Widgets"; color: "#ececee"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Text { text: "Toggle visibility, move within a group or set a hex accent."; color: "#c5c6ca"; font.pixelSize: 12 }
    Repeater {
        model: ["left","center","right"]
        Column {
            id: group
            required property string modelData
            width: view.width
            spacing: 4
            Text { text: group.modelData === "left" ? "Left" : group.modelData === "center" ? "Center" : "Right"; color: "#b9babc" }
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
                    Controls.TextField {
                        width: 100; height: 30
                        color: acceptableInput ? "#ececee" : "#ffacb7"
                        background: Rectangle { radius: 5; color: "#17181a"; border.color: Prefs.data.accents[entry.modelData] || "#484b51" }
                        placeholderText: "Default"
                        placeholderTextColor: "#b9babc"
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
