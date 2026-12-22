import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Bluetooth
import qs.services
import qs.components

Column {
    id: view
    signal closeRequested()
    readonly property var adapters: Bluetooth.adapters.values
    readonly property bool powered: adapters.some(a => a.enabled)
    readonly property int connectedCount: adapters.reduce((count, a) => count + a.devices.values.filter(d => d.connected).length, 0)
    readonly property bool connected: connectedCount > 0
    spacing: 8

    component Label: Text {
        color: Theme.foreground
        font.family: "Roboto"
        font.pixelSize: 13
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    Label {
        text: "Bluetooth" + (view.connected ? "  ·  " + view.connectedCount + " connected" : "")
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }
    Label {
        visible: !view.adapters.length
        text: "No Bluetooth adapter found"
        color: Theme.secondary
    }
    Flickable {
        width: parent.width
        height: Math.min(290, groups.implicitHeight)
        contentHeight: groups.implicitHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        Column {
            id: groups
            width: parent.width - 6
            spacing: 10
            Repeater {
                model: view.adapters
                Column {
                    id: group
                    required property var modelData
                    readonly property var radio: modelData
                    readonly property var devices: radio.devices.values
                        .filter(d => d.connected || d.paired || d.bonded)
                        .sort((a,b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name))
                    width: groups.width
                    spacing: 5
                    Rectangle { width: parent.width; height: 1; color: Theme.divider }
                    Row {
                        width: parent.width
                        spacing: 6
                        Label {
                            width: parent.width - power.width - 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: group.radio.name + (view.adapters.length > 1 ? "  ·  " + group.radio.adapterId : "")
                            color: Theme.foreground
                        }
                        Chip {
                            id: power
                            actionable: true
                            enabled: [BluetoothAdapterState.Enabled, BluetoothAdapterState.Disabled].includes(group.radio.state)
                            text: enabled ? (group.radio.enabled ? "On" : "Off") : BluetoothAdapterState.toString(group.radio.state)
                            ink: group.radio.enabled ? Theme.ink(Theme.colors.accent) : Theme.secondary
                            color: hovered ? "#35ffffff" : "#18ffffff"
                            onClicked: group.radio.enabled = !group.radio.enabled
                        }
                    }
                    Label {
                        visible: group.radio.enabled && !group.devices.length
                        text: "No paired devices"
                        color: Theme.secondary
                    }
                    Repeater {
                        model: group.radio.enabled ? group.devices : []
                        Rectangle {
                            id: row
                            required property var modelData
                            readonly property var device: modelData
                            readonly property bool busy: device.state === BluetoothDeviceState.Connecting
                                || device.state === BluetoothDeviceState.Disconnecting
                            width: group.width
                            height: 49
                            radius: 8
                            color: "#18000000"
                            Column {
                                x: 9
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - action.width - 20
                                spacing: 2
                                Label {
                                    width: parent.width
                                    text: row.device.name || row.device.deviceName || "Bluetooth device"
                                    font.weight: Font.Medium
                                }
                                Label {
                                    width: parent.width
                                    color: row.device.connected ? Theme.ink(Theme.colors.accent) : Theme.secondary
                                    font.pixelSize: 12
                                    text: (row.busy ? BluetoothDeviceState.toString(row.device.state)
                                        : row.device.connected ? "Connected" : "Paired")
                                        + (row.device.connected && row.device.batteryAvailable
                                            ? "  ·  " + Math.round(row.device.battery*100) + "% battery" : row.device.connected ? "  ·  Battery unavailable" : "")
                                }
                            }
                            Chip {
                                id: action
                                anchors.right: parent.right
                                anchors.rightMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                enabled: !row.busy && !row.device.blocked
                                actionable: true
                                text: row.device.blocked ? "Blocked" : row.busy ? "…" : row.device.connected ? "Disconnect" : "Connect"
                                onClicked: {
                                    if (row.device.connected) row.device.disconnect()
                                    else row.device.connect()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Chip {
        width: parent.width
        text: "Advanced Bluetooth settings"
        command: ["blueman-manager"]
        onClicked: view.closeRequested()
    }
}
