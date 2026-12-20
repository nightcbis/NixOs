import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Column {
    id: view
    required property bool active
    required property bool expanded
    signal closeRequested()
    signal manageRequested()
    spacing: 9
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected)
        ?? devices.find(d => d.type === DeviceType.Wifi)
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected)
    readonly property var link: wired ?? (wifi?.connected ? wifi : null)
    readonly property var networks: (wifi?.networks.values ?? []).filter(n => n.name)
        .sort((a,b) => b.signalStrength - a.signalStrength)
    readonly property var current: networks.find(n => n.connected)
    property var selected: null
    property bool forgetting: false
    property string message: ""
    property var prev: []
    property var history: []
    property var latest: history[history.length - 1] ?? [0,0]
    function reset() {
        selected = null
        forgetting = false
        password.clear()
        message = ""
    }
    onSelectedChanged: { password.clear(); forgetting = false; message = "" }
    onExpandedChanged: reset()
    onActiveChanged: if (!active) { reset(); prev = []; history = [] }
    onLinkChanged: { prev = []; history = [] }
    onCurrentChanged: { prev = []; history = [] }
    function rate(n) {
        return n >= 1000000 ? (n/1000000).toFixed(1) + " MB/s" : Math.round(n/1000) + " kB/s"
    }
    function sample(line) {
        const a = line.split("\t")
        const dt = a[0] - prev[0]
        if (dt > 0) history = history.slice(-39).concat([[Math.max(0,(a[1]-prev[1])/dt), Math.max(0,(a[2]-prev[2])/dt)]])
        prev = a
        graph.requestPaint()
    }
    Variants {
        model: view.active && view.link ? [view.link] : []
        Process {
            required property var modelData
            running: true
            command: ["bash", Quickshell.shellPath("network.sh"), modelData.name, modelData.type === DeviceType.Wired ? "wired" : "wifi"]
            stdout: SplitParser { onRead: data => view.sample(data) }
        }
    }
    component Label: Text {
        color: Theme.colors.text
        font.family: "Roboto"
        font.pixelSize: 13
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Action: Chip {
        actionable: true
        color: hovered ? "#35ffffff" : "#18ffffff"
        opacity: enabled ? 1 : 0.5
    }
    Row {
        width: parent.width
        Label {
            width: parent.width - 56
            text: view.wired ? "Ethernet  ·  " + view.wired.name : view.current?.name ?? (Networking.wifiEnabled ? "Disconnected" : "Wi-Fi off")
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
        Label {
            width: 56
            horizontalAlignment: Text.AlignRight
            color: Theme.colors.accent
            text: !view.wired && view.current ? Math.round(view.current.signalStrength*100) + "%" : ""
        }
    }
    Label {
        width: parent.width
        visible: !!view.link
        text: [view.prev[3],view.wired ? "" : view.prev[4],view.prev[5]].filter(Boolean).join("  ·  ") || "Reading link…"
        color: "#c5c6ca"
        font.pixelSize: 12
    }
    Label {
        width: parent.width
        visible: !!view.link
        text: "Connected  ·  " + (view.prev[6] || "Checking VPN…")
        color: view.prev[6] === "VPN active" ? Theme.colors.accent : Theme.colors.muted
    }
    Canvas {
        id: graph
        visible: !!view.link
        width: parent.width
        height: 48
        onPaint: {
            const c = getContext("2d")
            c.clearRect(0,0,width,height)
            c.fillStyle = "#26000000"
            c.fillRect(0,0,width,height)
            const data = view.history
            const peak = data.reduce((p,s) => Math.max(p,s[0],s[1]),1000)
            for (let j=0;j<2;j++) {
                c.beginPath()
                c.strokeStyle = j ? Theme.colors.warning : Theme.colors.accent
                c.lineWidth = 2
                for (let i=0;i<data.length;i++) {
                    const x = width*(40-data.length+i)/39
                    const y = height-2-data[i][j]/peak*(height-4)
                    if (i) c.lineTo(x,y)
                    else c.moveTo(x,y)
                }
                c.stroke()
            }
        }
    }
    Row {
        visible: !!view.link
        width: parent.width
        Label { width: parent.width/2; color: Theme.colors.accent; text: "↓  " + view.rate(view.latest[0]) }
        Label { width: parent.width/2; horizontalAlignment: Text.AlignRight; color: Theme.colors.warning; text: "↑  " + view.rate(view.latest[1]) }
    }
    Chip {
        width: parent.width
        visible: !!view.wifi && !view.wired && !view.expanded
        actionable: true
        text: "Manage Wi-Fi"
        onClicked: view.manageRequested()
    }
    Process {
        id: scan
        command: ["nmcli", "device", "wifi", "rescan", "ifname", view.wifi?.name ?? ""]
        onExited: code => { if (code) view.message = "Scan unavailable. Try again shortly." }
    }
    Column {
        visible: view.expanded
        width: parent.width
        spacing: 8
        Rectangle { width: parent.width; height: 1; color: "#24ffffff" }
        Row {
            spacing: 6
            Action {
                text: Networking.wifiEnabled ? "Wi-Fi on" : "Wi-Fi off"
                enabled: Networking.wifiHardwareEnabled
                onClicked: { view.reset(); Networking.wifiEnabled = !Networking.wifiEnabled }
            }
            Action {
                text: scan.running ? "Scanning…" : "Rescan"
                enabled: !!view.wifi && Networking.wifiEnabled && !scan.running
                onClicked: { view.message = ""; scan.running = true }
            }
            Action { text: "×"; onClicked: view.closeRequested() }
        }
        Label {
            visible: !view.networks.length
            text: !view.wifi ? "No wireless adapter" : !Networking.wifiEnabled ? "Wi-Fi disabled" : "No networks found. Try Rescan."
        }
        ListView {
            width: parent.width
            height: Math.min(count,5)*34
            clip: true
            model: view.networks
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 34
                radius: 7
                color: view.selected === modelData ? "#30ffffff" : hit.containsMouse ? "#18ffffff" : "transparent"
                Label {
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 132
                    text: modelData.name
                    color: modelData.connected ? Theme.colors.accent : Theme.colors.text
                }
                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#c5c6ca"
                    font.pixelSize: 12
                    text: (modelData.connected ? "Connected" : modelData.known ? "Saved" : modelData.security === WifiSecurityType.Open ? "Open" : "Secure")
                        + "  " + Math.round(modelData.signalStrength*100) + "%"
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.selected = view.selected === modelData ? null : modelData
                }
            }
        }
        Controls.TextField {
            id: password
            width: parent.width
            visible: !!view.selected && !view.selected.known && !view.selected.connected
                && [WifiSecurityType.WpaPsk,WifiSecurityType.Wpa2Psk,WifiSecurityType.Sae].includes(view.selected.security)
            placeholderText: "Wi-Fi password"
            echoMode: TextInput.Password
            onAccepted: if (primary.enabled) primary.clicked()
        }
        Row {
            visible: !!view.selected
            spacing: 6
            Action {
                id: primary
                enabled: !!view.selected && !view.selected.stateChanging && (!password.visible || password.text.length > 0)
                text: view.selected?.stateChanging ? "Working…" : view.selected?.connected ? "Disconnect" : "Connect"
                onClicked: {
                    const n = view.selected
                    if (!n) return
                    view.message = ""
                    if (n.connected) n.disconnect()
                    else if (password.visible) { n.connectWithPsk(password.text); password.clear() }
                    else if (n.known || n.security === WifiSecurityType.Open) n.connect()
                    else Quickshell.execDetached(["nm-connection-editor"])
                }
            }
            Action {
                visible: !!view.selected?.known
                text: view.forgetting ? "Confirm forget" : "Forget"
                onClicked: {
                    if (!view.forgetting) view.forgetting = true
                    else { view.selected.forget(); view.reset() }
                }
            }
        }
        Connections {
            target: view.selected ?? null
            function onConnectionFailed(reason) { view.message = "Connection failed. Check network settings." }
        }
        Label { visible: !!view.message; width: parent.width; color: Theme.colors.warning; text: view.message }
    }
    Chip {
        width: parent.width
        text: "Advanced network settings"
        command: ["nm-connection-editor"]
        onClicked: view.closeRequested()
    }
}
