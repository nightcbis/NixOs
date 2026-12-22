import QtQuick
import qs.services
import qs.components

Column {
    id: details
    required property var stats
    required property var history
    readonly property real design: Number(stats[4])
    readonly property real full: Number(stats[5])
    readonly property bool valid: design > 0 && full > 0
    readonly property real health: valid ? 100 * full / design : 0
    spacing: 6
    function capacity(value) {
        if (!(value > 0)) return "Unavailable"
        return stats[7] === "Wh" ? (value/1e6).toFixed(1) + " Wh" : Math.round(value/1000) + " mAh"
    }
    component Stat: Row {
        required property string title
        required property string value
        width: details.width
        Text { width: parent.width * 0.53; color: Theme.secondary; font.pixelSize: 13; text: parent.title }
        Text { width: parent.width * 0.47; horizontalAlignment: Text.AlignRight; color: Theme.foreground; font.pixelSize: 13; text: parent.value }
    }
    Rectangle { width: parent.width; height: 1; color: "#35ffffff" }
    Stat { title: "Battery health"; value: details.valid ? details.health.toFixed(1) + "%" : "Unavailable" }
    Stat { title: "Estimated wear"; value: details.valid ? Math.max(0,100-details.health).toFixed(1) + "%" : "Unavailable" }
    Stat { title: "Charge cycles"; value: details.stats[6] || "Unavailable" }
    Stat { title: "Design capacity"; value: details.capacity(details.design) }
    Stat { title: "Full charge now"; value: details.capacity(details.full) }
    Stat { title: "Remaining"; value: details.capacity(Number(details.stats[8])) }
    Rectangle { width: parent.width; height: 1; color: "#35ffffff" }
    Stat { title: details.stats[1] === "Charging" ? "Charging power" : "Battery power"; value: details.stats[3] ? details.stats[3] + " W" : "Unavailable" }
    HistoryGraph {
        width: parent.width
        samples: details.history
        peak: Math.max(10, Math.ceil(samples.reduce((n,p) => Math.max(n,p.watts),0)/10)*10)
        formatTick: n => n + " W"
        series: [{key:"watts",color:Prefs.ink("Battery", Theme.colors.accent)}]
    }
}
