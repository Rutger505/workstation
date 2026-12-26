import QtQuick
import QtQuick.Controls
import Quickshell
import qs.common

MouseArea {
  id: root
  implicitWidth: date.implicitWidth + 23 + time.width
  implicitHeight: Theme.barHeight
  hoverEnabled: true

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  Bubble {
    anchors.fill: parent
  }

  Label {
    id: date
    x: 13
    anchors.verticalCenter: parent.verticalCenter
    text: Qt.formatDateTime(clock.date, "ddd dd MMM")
  }

  Rectangle {
    id: time
    anchors.right: parent.right
    width: timeLabel.implicitWidth + 23
    height: parent.height
    topRightRadius: height / 2
    bottomRightRadius: height / 2
    color: Theme.accent

    Label {
      id: timeLabel
      x: 10
      anchors.verticalCenter: parent.verticalCenter
      text: Qt.formatDateTime(clock.date, "HH:mm")
      color: Theme.background
      font.bold: true
    }
  }

  Tooltip {
    target: root
    show: root.containsMouse
    hasContent: true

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
}
