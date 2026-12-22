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
  readonly property real flare: 6
  readonly property real sideLength: Math.hypot(slant, height)
  readonly property real dx: slant / sideLength
  readonly property real dy: height / sideLength

  // A flush side sits against the screen edge: no slant or rounding
  readonly property real leftSlant: flushLeft ? 0 : slant
  readonly property real leftRadius: flushLeft ? 0 : Theme.radius
  readonly property real leftFlare: flushLeft ? 0 : flare
  readonly property real rightSlant: flushRight ? 0 : slant
  readonly property real rightRadius: flushRight ? 0 : Theme.radius
  readonly property real rightFlare: flushRight ? 0 : flare

  implicitWidth: empty ? 0 : row.implicitWidth + 8 + leftSlant + rightSlant
  implicitHeight: Theme.barHeight
  Layout.leftMargin: empty ? 0 : 8

  Shape {
    anchors.fill: parent
    visible: !root.empty
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillColor: Theme.surface
      strokeWidth: -1
      startX: -root.leftFlare
      startY: 0

      PathQuad { x: root.leftFlare * root.dx; y: root.leftFlare * root.dy; controlX: 0; controlY: 0 }
      PathLine { x: root.leftSlant - root.leftRadius * root.dx; y: root.height - root.leftRadius * root.dy }
      PathQuad { x: root.leftSlant + root.leftRadius; y: root.height; controlX: root.leftSlant; controlY: root.height }
      PathLine { x: root.width - root.rightSlant - root.rightRadius; y: root.height }
      PathQuad { x: root.width - root.rightSlant + root.rightRadius * root.dx; y: root.height - root.rightRadius * root.dy; controlX: root.width - root.rightSlant; controlY: root.height }
      PathLine { x: root.width - root.rightFlare * root.dx; y: root.rightFlare * root.dy }
      PathQuad { x: root.width + root.rightFlare; y: 0; controlX: root.width; controlY: 0 }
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
