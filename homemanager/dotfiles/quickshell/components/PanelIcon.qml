import QtQuick
import qs.services

Chip {
    width: Prefs.iconWidth
    Accessible.name: hint
    Accessible.role: Accessible.Button
    opacity: enabled ? 1 : 0.4
}
