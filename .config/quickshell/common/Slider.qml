import QtQuick

Item {
  id: root
  property int percent
  property int minimum: 0
  property bool muted
  // On a selected row, whose background is the accent color
  property bool onAccent
  readonly property color mutedColor: onAccent ? Qt.alpha(Theme.background, 0.5) : Theme.muted
  signal moved(int percent)

  anchors.fill: parent

  Rectangle {
    id: track
    anchors.left: parent.left
    anchors.right: value.left
    anchors.verticalCenter: parent.verticalCenter
    height: 6
    radius: 3
    color: root.onAccent ? Qt.alpha(Theme.background, 0.25) : Theme.border

    Rectangle {
      width: parent.width * Math.min(root.percent, 100) / 100
      height: parent.height
      radius: parent.radius
      color: root.muted ? root.mutedColor : root.onAccent ? Theme.background : Theme.accent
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
    color: root.muted ? root.mutedColor : root.onAccent ? Theme.background : Theme.text
  }
}
