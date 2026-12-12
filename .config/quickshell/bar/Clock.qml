import QtQuick
import QtQuick.Controls
import Quickshell
import qs.common

Module {
  id: root
  text: Qt.formatDateTime(clock.date, "ddd dd MMM HH:mm")
  hasTooltip: true

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  Label {
    anchors.horizontalCenter: parent.horizontalCenter
    text: Qt.formatDate(clock.date, "MMMM yyyy")
  }

  DayOfWeekRow {
    width: grid.width
    delegate: Label {
      required property string shortName
      text: shortName.slice(0, 2)
      horizontalAlignment: Text.AlignHCenter
      color: Theme.muted
    }
  }

  MonthGrid {
    id: grid
    month: clock.date.getMonth()
    year: clock.date.getFullYear()
    spacing: 0
    delegate: Label {
      required property var model
      text: model.day
      horizontalAlignment: Text.AlignHCenter
      color: model.today ? Theme.accent : model.month === grid.month ? Theme.text : Theme.muted
      font.bold: model.today
      width: 28
    }
  }
}
