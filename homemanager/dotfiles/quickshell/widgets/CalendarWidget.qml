import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import qs.components
import qs.services

Chip {
    required property var panel
    actionable: true
    id: clockChip
    PopupMark { active: calendarPopup.showing }
    visible: Prefs.shown("Clock")
    horizontalPadding: 5
    ink: Prefs.ink("Clock", Theme.colors.clock)
    property bool showDate: false
    text: Qt.formatDateTime(clock.date, showDate ? "yyyy-MM-dd HH:mm:ss" : "dddd HH:mm:ss")
    onClicked: showDate = !showDate
    SystemClock { id: clock; precision: SystemClock.Seconds }

    BarPopup {
        id: calendarPopup
        panel: clockChip.panel
        trigger: clockChip
        property int monthOffset: 0
        readonly property date shownMonth: new Date(clock.date.getFullYear(),
            clock.date.getMonth() + monthOffset, 1, 12)
        implicitWidth: 360
        implicitHeight: 280
        readonly property color weekColor: Theme.ink(Theme.colors.warning)
        onVisibleChanged: if (!visible) monthOffset = 0

        Item {
            x: 40
            width: 280
            height: Math.max(0, calendarPopup.revealedHeight - 12)
            clip: true
            Chip {
                y: 8
                width: 35; height: 34
                text: "◀"
                actionable: true
                Accessible.role: Accessible.Button
                Accessible.name: "Previous month"
                onClicked: calendarPopup.monthOffset--
            }
            Chip {
                y: 8
                anchors.right: parent.right
                width: 35; height: 34
                text: "▶"
                actionable: true
                Accessible.role: Accessible.Button
                Accessible.name: "Next month"
                onClicked: calendarPopup.monthOffset++
            }
            Text {
                y: 14
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(calendarPopup.shownMonth, "MMMM yyyy")
                color: Theme.foreground
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                y: 53
                width: 35
                horizontalAlignment: Text.AlignHCenter
                text: "Wk"
                color: calendarPopup.weekColor
                font.pixelSize: 12
            }
            Controls.DayOfWeekRow {
                x: 35; y: 48
                width: 245; height: 25
                locale: days.locale
                padding: 0; spacing: 0
                delegate: Text {
                    required property string shortName
                    text: shortName
                    color: Theme.colors.accent
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Controls.WeekNumberColumn {
                y: 76
                width: 35; height: days.height
                month: days.month; year: days.year
                locale: days.locale
                padding: 0; spacing: 0
                delegate: Text {
                    required property int weekNumber
                    text: weekNumber
                    color: calendarPopup.weekColor
                    font.bold: true
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Controls.MonthGrid {
                id: days
                x: 35; y: 76
                width: 245; height: 186
                padding: 0; spacing: 0
                locale: Qt.locale("en_GB")
                month: calendarPopup.shownMonth.getMonth()
                year: calendarPopup.shownMonth.getFullYear()
                delegate: Item {
                    required property var model
                    readonly property bool today: calendarPopup.monthOffset === 0
                        && model.month === days.month && model.day === clock.date.getDate()
                    Rectangle {
                        anchors.centerIn: parent
                        width: 28; height: 28; radius: 8
                        color: today ? Theme.colors.accent : "transparent"
                    }
                    Text {
                        anchors.centerIn: parent
                        text: model.day
                        color: today ? Theme.readable(Theme.colors.focusText, Theme.colors.accent)
                            : model.month === days.month ? Theme.foreground : Theme.secondary
                        font.pixelSize: model.month === days.month ? 14 : 12
                        font.bold: today
                    }
                }
            }
        }
    }
}
