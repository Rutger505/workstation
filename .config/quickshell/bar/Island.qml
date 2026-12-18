import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.common

// Stays visible and collapses to nothing when empty: hiding it would hide its children too, so they could never bring it back
Item {
  id: root
  default property alias content: row.data
  readonly property bool empty: row.implicitWidth === 0
  readonly property real flare: 8
  readonly property real radius: 10

  implicitWidth: empty ? 0 : row.implicitWidth + 8 + 2 * flare
  implicitHeight: 30
  Layout.leftMargin: empty ? 0 : 8

  // The path starts and ends above the window so the stroke along the screen edge is clipped away
  Shape {
    anchors.fill: parent
    visible: !root.empty
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Theme.background
      strokeColor: Theme.border
      strokeWidth: 1
      startX: 0
      startY: -2

      PathLine { x: 0; y: 0 }
      PathArc { x: root.flare; y: root.flare; radiusX: root.flare; radiusY: root.flare }
      PathLine { x: root.flare; y: root.height - root.radius }
      PathArc { x: root.flare + root.radius; y: root.height; radiusX: root.radius; radiusY: root.radius; direction: PathArc.Counterclockwise }
      PathLine { x: root.width - root.flare - root.radius; y: root.height }
      PathArc { x: root.width - root.flare; y: root.height - root.radius; radiusX: root.radius; radiusY: root.radius; direction: PathArc.Counterclockwise }
      PathLine { x: root.width - root.flare; y: root.flare }
      PathArc { x: root.width; y: 0; radiusX: root.flare; radiusY: root.flare }
      PathLine { x: root.width; y: -2 }
    }
  }

  RowLayout {
    id: row
    anchors.centerIn: parent
    height: 28
    spacing: 0
  }
}
