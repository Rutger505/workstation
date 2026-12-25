import QtQuick
import qs.common
import "layout.js" as Layout

// The displays as they are placed, to scale, to drag around; ones that show nothing of their own stand on the right
Item {
  id: root
  property var displays: []
  property var layout: []
  property string selected
  signal picked(string name)
  signal arranged(var layout)

  readonly property int gap: 6
  readonly property int snap: 8
  property var preview: null
  readonly property var boxes: {
    const placed = Layout.normalized(layout);
    let right = Math.max(0, ...placed.map(box => box.x + box.w));
    for (const display of displays.filter(display => !display.extended)) {
      placed.push({ name: display.name, x: right + 200, y: 0, w: 1920, h: 1080 });
      right += 2120;
    }
    return placed;
  }
  readonly property real spanX: Math.max(...boxes.map(box => box.x + box.w))
  readonly property real spanY: Math.max(...boxes.map(box => box.y + box.h))
  readonly property real ratio: boxes.length === 0 ? 0 : Math.min(width / spanX, height / spanY)
  readonly property real offsetX: (width - spanX * ratio) / 2
  readonly property real offsetY: (height - spanY * ratio) / 2

  // Where the dragged display ends up
  Rectangle {
    readonly property var spot: root.preview?.find(box => box.name === root.selected) ?? null
    visible: spot !== null
    x: root.offsetX + (spot?.x ?? 0) * root.ratio + root.gap / 2
    y: root.offsetY + (spot?.y ?? 0) * root.ratio + root.gap / 2
    width: (spot?.w ?? 0) * root.ratio - root.gap
    height: (spot?.h ?? 0) * root.ratio - root.gap
    z: 2
    radius: Theme.innerRadius
    color: "transparent"
    border.width: 2
    border.color: Theme.accent
  }

  Repeater {
    // A count, so a refresh during a drag keeps the dragged item
    model: root.boxes.length

    Rectangle {
      id: box
      required property int index
      readonly property var place: root.boxes[index] ?? { name: "", x: 0, y: 0, w: 0, h: 0 }
      readonly property var display: root.displays.find(display => display.name === place.name) ?? null
      readonly property bool extended: display?.extended ?? false
      readonly property bool active: place.name === root.selected
      property point moved: Qt.point(0, 0)
      x: root.offsetX + place.x * root.ratio + root.gap / 2 + moved.x
      y: root.offsetY + place.y * root.ratio + root.gap / 2 + moved.y
      z: mouse.dragging ? 1 : 0
      opacity: mouse.dragging ? 0.6 : 1
      width: place.w * root.ratio - root.gap
      height: place.h * root.ratio - root.gap
      radius: Theme.innerRadius
      color: active ? Theme.accent : extended ? Theme.border : "transparent"
      border.width: 1
      border.color: active ? Theme.accent : Theme.muted

      Column {
        anchors.centerIn: parent
        width: parent.width - 8

        MenuLabel {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          text: box.place.name
          color: box.active ? Theme.background : Theme.text
        }

        MenuLabel {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          font.pixelSize: Theme.menuFontSize - 2
          text: box.display?.disabled ? "off" : box.display?.mirror ? `mirror of ${box.display.mirrorOf}` : `${box.place.x}, ${box.place.y}`
          color: box.active ? Theme.background : Theme.muted
        }
      }

      MouseArea {
        id: mouse
        property point start
        property bool dragging
        anchors.fill: parent
        cursorShape: box.extended && root.layout.length > 1 ? Qt.SizeAllCursor : Qt.ArrowCursor

        function stop(): void {
          dragging = false;
          box.moved = Qt.point(0, 0);
          root.preview = null;
        }

        onPressed: event => {
          start = mapToItem(root, event.x, event.y);
          root.picked(box.place.name);
        }
        onPositionChanged: event => {
          if (!box.extended || root.layout.length < 2)
            return;
          const now = mapToItem(root, event.x, event.y);
          const moved = Qt.point(now.x - start.x, now.y - start.y);
          if (!dragging && Math.hypot(moved.x, moved.y) < Qt.styleHints.startDragDistance)
            return;
          dragging = true;
          box.moved = moved;
          root.preview = Layout.moved(root.boxes.filter(other => root.layout.some(placed => placed.name === other.name)), box.place.name,
            box.place.x + moved.x / root.ratio, box.place.y + moved.y / root.ratio, root.snap / root.ratio);
        }
        onReleased: {
          const layout = root.preview;
          stop();
          if (layout)
            root.arranged(layout);
        }
        onCanceled: stop()
      }
    }
  }
}
