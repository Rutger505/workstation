import QtQuick
import qs.common

// The displays as they are placed, to scale; ones that show nothing of their own stand on the right
Item {
  id: root
  property var displays: []
  property string selected
  signal picked(string name)

  readonly property int gap: 6
  readonly property var boxes: {
    const placed = displays.filter(display => display.extended).map(display => ({ display, x: display.x, y: display.y, w: display.logicalWidth, h: display.logicalHeight }));
    const top = Math.min(0, ...placed.map(box => box.y));
    let right = Math.max(0, ...placed.map(box => box.x + box.w));
    for (const display of displays.filter(display => !display.extended)) {
      placed.push({ display, x: right + 200, y: placed.length > 0 ? top : 0, w: 1920, h: 1080 });
      right += 2120;
    }
    return placed;
  }
  readonly property real minX: Math.min(...boxes.map(box => box.x))
  readonly property real minY: Math.min(...boxes.map(box => box.y))
  readonly property real spanX: Math.max(...boxes.map(box => box.x + box.w)) - minX
  readonly property real spanY: Math.max(...boxes.map(box => box.y + box.h)) - minY
  readonly property real ratio: boxes.length === 0 ? 0 : Math.min(width / spanX, height / spanY)

  Repeater {
    model: root.boxes

    Rectangle {
      id: box
      required property var modelData
      readonly property var display: modelData.display
      readonly property bool active: display.name === root.selected
      x: (root.width - root.spanX * root.ratio) / 2 + (modelData.x - root.minX) * root.ratio + root.gap / 2
      y: (root.height - root.spanY * root.ratio) / 2 + (modelData.y - root.minY) * root.ratio + root.gap / 2
      width: modelData.w * root.ratio - root.gap
      height: modelData.h * root.ratio - root.gap
      radius: Theme.innerRadius
      color: active ? Theme.accent : display.extended ? Theme.border : "transparent"
      border.width: 1
      border.color: active ? Theme.accent : Theme.muted

      Column {
        anchors.centerIn: parent
        width: parent.width - 8

        Label {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          text: box.display.name
          color: box.active ? Theme.background : Theme.text
        }

        Label {
          visible: text !== ""
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          font.pixelSize: Theme.fontSize - 2
          text: box.display.disabled ? "off" : box.display.mirror ? "mirror" : ""
          color: box.active ? Theme.background : Theme.muted
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.picked(box.display.name)
      }
    }
  }
}
