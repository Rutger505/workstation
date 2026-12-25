import QtQuick

Item {
  id: root
  property int percent
  property int minimum: 0
  property bool muted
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
      width: parent.width * Math.min(root.percent, 100) / 100
      height: parent.height
      radius: parent.radius
      color: root.muted ? Theme.muted : Theme.accent
    }
  }

  MouseArea {
    anchors.left: track.left
    anchors.right: track.right
    height: parent.height
    preventStealing: true
    function move(x: real): void {
      root.moved(Math.max(root.minimum, Math.min(100, Math.round(100 * x / width))));
    }
    onPressed: mouse => move(mouse.x)
    onPositionChanged: mouse => move(mouse.x)
  }

  MenuLabel {
    id: value
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: 4 * Theme.menuFontSize
    horizontalAlignment: Text.AlignRight
    text: root.percent + "%"
    color: root.muted ? Theme.muted : Theme.text
  }
}
