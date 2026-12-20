import QtQuick
Chip {
    actionable: true
    height: 30
    color: hovered ? "#53565b" : "#383a40"
    ink: "#ececee"
    opacity: enabled ? 1 : 0.4
}
