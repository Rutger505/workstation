import QtQuick
import qs.common

Item {
  id: root
  property int percent
  signal moved(int percent)

  anchors.fill: parent

  Rectangle {
    id: track
    anchors.left: parent.left
    anchors.right: value.left
    anchors.verticalCenter: parent.verticalCenter
    height: 6
    radius: 3
    color: Theme.border

    Rectangle {
      width: parent.width * root.percent / 100
      height: parent.height
      radius: parent.radius
      color: Theme.accent
    }
  }

  MouseArea {
    anchors.left: track.left
    anchors.right: track.right
    height: parent.height
    preventStealing: true
    function move(x: real): void {
      root.moved(Math.max(1, Math.min(100, Math.round(100 * x / width))));
    }
    onPressed: mouse => move(mouse.x)
    onPositionChanged: mouse => move(mouse.x)
  }

  Label {
    id: value
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: 4 * Theme.fontSize
    horizontalAlignment: Text.AlignRight
    text: root.percent + "%"
  }
}
