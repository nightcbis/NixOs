pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root
    property string cpu
    property var cpuHistory: []
    property real ramTotal: -1
    property real ramAvailable: -1
    property bool gameModeActive: false
    property var gpuHistory: []
    property int gpuUsage: -1

    // Reading the count must not start an idle GameMode daemon.
    Process {
        id: gameModeCheck
        command: ["busctl", "--user", "--auto-start=no", "get-property",
                  "com.feralinteractive.GameMode", "/com/feralinteractive/GameMode",
                  "com.feralinteractive.GameMode", "ClientCount"]
        stdout: StdioCollector { id: gameModeCount }
        stderr: StdioCollector {}
        onExited: code => {
            root.gameModeActive = code === 0 && Number(gameModeCount.text.trim().split(" ")[1]) > 0
        }
    }
    // Watch registrations and daemon restarts without activating GameMode.
    Process {
        id: gameModeEvents
        running: true
        command: ["dbus-monitor", "--session", "--profile",
                  "type='signal',path='/com/feralinteractive/GameMode',interface='com.feralinteractive.GameMode'",
                  "type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='com.feralinteractive.GameMode'"]
        stdout: SplitParser {
            onRead: line => {
                if (/\t(GameRegistered|GameUnregistered|NameOwnerChanged)$/.test(line)) refreshGameMode.restart()
            }
        }
    }
    Timer {
        id: refreshGameMode
        interval: 100
        onTriggered: {
            if (gameModeCheck.running) restart()
            else gameModeCheck.running = true
        }
    }
    // Reconcile missed signals, falling back to polling if monitoring is unavailable.
    Timer {
        interval: gameModeEvents.running ? 30000 : 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: refreshGameMode.restart()
    }

    property var status: ["", "", "", ""]
    property var powerHistory: []
    readonly property bool sharing: status[9] === "1" || Pipewire.links.values.some(l =>
        l.state === PwLinkState.Active && /screencast|xdg-desktop-portal|screen.?capture/i.test(l.source?.name || ""))

    Process {
        running: true
        command: ["bash", "-c", 'shopt -s nullglob; exec gawk -f "$1" -- /sys/class/drm/card[0-9]*/device/gpu_busy_percent',
                  "monitor", Quickshell.shellPath("scripts/cpu.awk")]
        stdout: SplitParser {
            onRead: data => {
                const fields = data.split("\t")
                // The first /proc/stat reading is an average since boot.
                const usage = parseInt(fields[0].split(" ").pop(), 10)
                if (root.cpu && isFinite(usage)) {
                    const time = Date.now()
                    root.cpuHistory = root.cpuHistory.filter(p => p.time > time - 60000 && p.time < time)
                        .concat([{time, usage: Math.max(0, Math.min(100, usage))}])
                }
                const gpu = Number(fields[3])
                root.gpuUsage = Number.isFinite(gpu) && gpu >= 0 && gpu <= 100 ? gpu : -1
                if (root.gpuUsage >= 0) {
                    const now = Date.now()
                    root.gpuHistory = root.gpuHistory.filter(p => p.time > now - 60000 && p.time < now)
                        .concat([{time: now, usage: gpu}])
                } else root.gpuHistory = []
                root.cpu = fields[0]
                root.ramTotal = Number(fields[1])
                root.ramAvailable = Number(fields[2])
            }
        }
    }
    Process {
        running: true
        command: ["bash", Quickshell.shellPath("scripts/status.sh")]
        stdout: SplitParser { onRead: data => {
            root.status = data.split("\t")
            const now = Date.now()
            const points = root.powerHistory.filter(p => now-p.time <= 60000)
            if (root.status[3]) points.push({time:now,watts:Number(root.status[3])})
            root.powerHistory = points
        } }
    }
}
