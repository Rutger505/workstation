import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.common

// Stays visible and collapses to nothing when empty: hiding it would hide its children too, so they could never bring it back
Item {
  id: root
  default property alias content: row.data
  readonly property bool empty: row.implicitWidth === 0
  readonly property real slant: 12
  readonly property real radius: 8
  readonly property real flare: 6
  readonly property real sideLength: Math.hypot(slant, height)
  readonly property real dx: slant / sideLength
  readonly property real dy: height / sideLength

  implicitWidth: empty ? 0 : row.implicitWidth + 8 + 2 * slant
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
      startX: -root.flare
      startY: -2

      PathLine { x: -root.flare; y: 0 }
      PathQuad { x: root.flare * root.dx; y: root.flare * root.dy; controlX: 0; controlY: 0 }
      PathLine { x: root.slant - root.radius * root.dx; y: root.height - root.radius * root.dy }
      PathQuad { x: root.slant + root.radius; y: root.height; controlX: root.slant; controlY: root.height }
      PathLine { x: root.width - root.slant - root.radius; y: root.height }
      PathQuad { x: root.width - root.slant + root.radius * root.dx; y: root.height - root.radius * root.dy; controlX: root.width - root.slant; controlY: root.height }
      PathLine { x: root.width - root.flare * root.dx; y: root.flare * root.dy }
      PathQuad { x: root.width + root.flare; y: 0; controlX: root.width; controlY: 0 }
      PathLine { x: root.width + root.flare; y: -2 }
    }
  }

  RowLayout {
    id: row
    anchors.centerIn: parent
    height: 28
    spacing: 0
  }
}
