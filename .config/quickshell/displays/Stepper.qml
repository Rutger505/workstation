import QtQuick
import qs.common

Row {
  id: root
  property string text
  property bool canDecrease
  property bool canIncrease
  signal stepped(int step)

  anchors.right: parent.right
  anchors.verticalCenter: parent.verticalCenter

  component Arrow: MenuLabel {
    id: arrow
    property int step
    width: 2 * Theme.menuFontSize
    horizontalAlignment: Text.AlignHCenter
    color: enabled ? Theme.accent : Theme.border

    MouseArea {
      anchors.fill: parent
      onClicked: root.stepped(arrow.step)
    }
  }

  Arrow {
    text: "‹"
    step: -1
    enabled: root.canDecrease
  }

  MenuLabel {
    width: 7 * Theme.menuFontSize
    horizontalAlignment: Text.AlignHCenter
    text: root.text
  }

  Arrow {
    text: "›"
    step: 1
    enabled: root.canIncrease
  }
}
