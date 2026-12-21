import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.common

// Stays visible and collapses to nothing when empty: hiding it would hide its children too, so they could never bring it back
Item {
  id: root
  default property alias content: row.data
  readonly property bool empty: row.implicitWidth === 0
  property bool flushLeft
  property bool flushRight
  readonly property real slant: 12
  readonly property real radius: 8
  readonly property real flare: 6
  readonly property real sideLength: Math.hypot(slant, height)
  readonly property real dx: slant / sideLength
  readonly property real dy: height / sideLength

  // A flush side sits against the screen edge: its edge lies just outside the window, so it has no stroke, slant or rounding
  readonly property real leftX: flushLeft ? -2 : 0
  readonly property real leftSlant: flushLeft ? 0 : slant
  readonly property real leftRadius: flushLeft ? 0 : radius
  readonly property real leftFlare: flushLeft ? 0 : flare
  readonly property real rightX: flushRight ? width + 2 : width
  readonly property real rightSlant: flushRight ? 0 : slant
  readonly property real rightRadius: flushRight ? 0 : radius
  readonly property real rightFlare: flushRight ? 0 : flare

  implicitWidth: empty ? 0 : row.implicitWidth + 8 + leftSlant + rightSlant
  implicitHeight: Theme.barHeight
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
      startX: root.leftX - root.leftFlare
      startY: -2

      PathLine { x: root.leftX - root.leftFlare; y: 0 }
      PathQuad { x: root.leftX + root.leftFlare * root.dx; y: root.leftFlare * root.dy; controlX: root.leftX; controlY: 0 }
      PathLine { x: root.leftX + root.leftSlant - root.leftRadius * root.dx; y: root.height - root.leftRadius * root.dy }
      PathQuad { x: root.leftX + root.leftSlant + root.leftRadius; y: root.height; controlX: root.leftX + root.leftSlant; controlY: root.height }
      PathLine { x: root.rightX - root.rightSlant - root.rightRadius; y: root.height }
      PathQuad { x: root.rightX - root.rightSlant + root.rightRadius * root.dx; y: root.height - root.rightRadius * root.dy; controlX: root.rightX - root.rightSlant; controlY: root.height }
      PathLine { x: root.rightX - root.rightFlare * root.dx; y: root.rightFlare * root.dy }
      PathQuad { x: root.rightX + root.rightFlare; y: 0; controlX: root.rightX; controlY: 0 }
      PathLine { x: root.rightX + root.rightFlare; y: -2 }
    }
  }

  RowLayout {
    id: row
    anchors.centerIn: parent
    anchors.horizontalCenterOffset: (root.leftSlant - root.rightSlant) / 2
    height: Theme.barHeight - 2
    spacing: 0
  }
}
