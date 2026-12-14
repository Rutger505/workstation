import QtQuick
import QtQuick.Layouts
import qs.common

// Stays visible and collapses to nothing when empty: hiding it would hide its children too, so they could never bring it back
Item {
  id: root
  default property alias content: row.data
  readonly property bool empty: row.implicitWidth === 0

  implicitWidth: empty ? 0 : row.implicitWidth + 8
  implicitHeight: 28
  Layout.leftMargin: empty ? 0 : 8

  Rectangle {
    anchors.fill: parent
    visible: !root.empty
    radius: height / 2
    color: Theme.background
    border.color: Theme.border
  }

  RowLayout {
    id: row
    anchors.centerIn: parent
    height: parent.height
    spacing: 0
  }
}
