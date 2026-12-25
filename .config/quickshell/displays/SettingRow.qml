import QtQuick
import qs.common

Rectangle {
  id: root
  property string label
  property bool current
  default property alias control: slot.data

  width: parent?.width ?? 0
  height: Theme.menuFontSize + 15
  radius: Theme.innerRadius
  color: current ? Theme.background : "transparent"

  MenuLabel {
    x: 8
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    color: root.current ? Theme.accent : Theme.muted
  }

  Item {
    id: slot
    anchors.left: parent.left
    anchors.leftMargin: 8 * Theme.menuFontSize
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.top: parent.top
    anchors.bottom: parent.bottom
  }
}
