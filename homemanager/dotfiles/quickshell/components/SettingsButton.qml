import QtQuick
import qs.services

Chip {
    actionable: true
    height: 30
    color: hovered ? Theme.controls.hover : Theme.controls.button
    ink: Theme.controls.text
    opacity: enabled ? 1 : 0.4
}
