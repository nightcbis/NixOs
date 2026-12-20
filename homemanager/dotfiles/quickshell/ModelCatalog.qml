pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: catalog
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/luna-models"
    property var rows: []
    property var registry: ({})
    property string transfer: ""
    property string progress: ""
    property string message: ""
    property bool cancelled: false
    readonly property bool checking: scan.running && scan.online
    readonly property var available: rows.filter(row => !row.digest || newer(row))
    readonly property int count: available.length
    property var pending: []
    property int batchSize: 0
    property int failures: 0
    function downloadAll() {
        if (transfer || checking || !count) return
        const tags = available.map(row => row.tag)
        batchSize = tags.length
        failures = 0
        pending = tags.slice(1)
        download(tags[0])
    }
    function newer(row) {
        const info = registry[row.tag]
        return !!row.digest && !!info && info.digest !== row.digest
    }
    function refresh(online) {
        if (scan.running || transfer) return
        scan.online = online
        if (online) message = ""
        scan.running = true
    }
    function download(tag) {
        if (transfer || checking) return
        message = ""
        progress = "Starting…"
        cancelled = false
        transfer = tag
        pull.running = true
    }
    function cancel() {
        pending = []
        cancelled = true
        pull.running = false
    }
    Timer {
        interval: 60000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: catalog.refresh(false)
    }
    Process {
        id: scan
        property bool online: false
        // Other hosts share this shell but do not have the Luna helper.
        command: ["bash", "-c", 'if test -x "$1"; then exec "$1" "$2"; fi',
                  "models", catalog.helper, online ? "check" : "list"]
        stdout: SplitParser {
            onRead: line => {
                const data = JSON.parse(line)
                if (data.error) { catalog.message = data.error; return }
                if (data.registry) {
                    catalog.registry = data.registry
                    catalog.message = Object.values(data.registry).some(v => !v)
                        ? "Some checks failed. Try again later." : "Checked the configured tags on Ollama."
                }
                catalog.rows = data.rows
            }
        }
        onExited: code => { if (code && !catalog.message) catalog.message = "Model check failed." }
    }
    Process {
        id: pull
        command: [catalog.helper, "pull", catalog.transfer]
        stdout: SplitParser {
            onRead: line => {
                const data = JSON.parse(line)
                if (data.error) catalog.message = data.error
                else catalog.progress = data.progress
            }
        }
        onExited: code => {
            if (catalog.batchSize && !catalog.cancelled) {
                if (code) catalog.failures++
                if (catalog.pending.length) {
                    catalog.transfer = catalog.pending[0]
                    catalog.pending = catalog.pending.slice(1)
                    catalog.progress = "Starting…"
                    catalog.message = ""
                    Qt.callLater(() => {
                        if (catalog.cancelled) catalog.finish()
                        else pull.running = true
                    })
                    return
                }
                catalog.message = catalog.failures
                    ? catalog.failures + " failed. Download all again to retry."
                    : "All downloads complete."
            } else if (!code) catalog.message = "Installed " + catalog.transfer
            else if (!catalog.message) catalog.message = "Download failed. Try again."
            catalog.finish()
        }
    }
    function finish() {
        if (cancelled) message = "Download stopped."
        batchSize = 0
        transfer = ""
        refresh(false)
    }
}
