//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import qs.launcher
import qs.services

ShellRoot {
    id: root
    readonly property var outputs: Quickshell.screens.filter(s => Prefs.outputs.includes(s.name))

    SleepPrompt { id: sleepPrompt }
    IpcHandler {
        target: "power"
        function askSleep(): void { sleepPrompt.ask() }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            if (root.outputs.length) launcherWindow.toggle(root.outputs[0])
        }
    }

    Launcher { id: launcherWindow }
    Variants {
        model: root.outputs
        Bar { launcher: launcherWindow }
    }
}
