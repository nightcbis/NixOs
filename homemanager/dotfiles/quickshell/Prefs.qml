pragma Singleton
import QtQuick
import QtCore
import Quickshell

Singleton {
    id: prefs
    readonly property var leftDefaults: ["Workspaces","CPU","Media"]
    readonly property var rightDefaults: ["Tray","Bluetooth","Clipboard","Network","Microphone","Volume","Battery","Settings","Clock"]
    readonly property var defaults: ({
        height:34, opacity:94, radius:10, icons:false, contrast:true,
        center:["Title"], left:leftDefaults, right:rightDefaults, hidden:[], accents:{}, screens:[], names:{}
    })
    readonly property var outputs: {
        const names = Quickshell.screens.map(s => s.name)
        const picked = names.filter(n => (data.screens.length ? data.screens : ["eDP-1","DP-1"]).includes(n))
        return picked.length ? picked : names.slice(0,1)
    }
    property var data: defaults
    property var presets: ({})
    Settings {
        id: store
        location: "file://" + (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/quickshell-layout.ini"
        category: "Bar"
    }
    Component.onCompleted: {
        try {
            const saved = JSON.parse(store.value("layout","{}"))
            data = Object.assign({},defaults,saved)
            presets = JSON.parse(store.value("presets","{}"))
        } catch (e) { console.warn("Using default bar layout") }
    }
    function set(key,value) {
        const copy = Object.assign({},data)
        copy[key] = value
        data = copy
        store.setValue("layout",JSON.stringify(data))
        store.sync()
    }
    function update(key,name,value) {
        const copy = Object.assign({},data[key])
        copy[name] = value
        set(key,copy)
    }
    function preset(name,values) {
        const copy = Object.assign({},presets)
        if (values) copy[name] = values
        else delete copy[name]
        presets = copy
        store.setValue("presets",JSON.stringify(copy))
        store.sync()
    }
    function shown(name) { return name === "Settings" || !data.hidden.includes(name) }
    function ink(name,fallback) { return Theme.readable(data.accents[name] || fallback || Theme.colors.text,Theme.colors.edge) }
    function move(side,index,step) {
        const list = data[side].slice()
        list.splice(index+step,0,list.splice(index,1)[0])
        set(side,list)
    }
}
