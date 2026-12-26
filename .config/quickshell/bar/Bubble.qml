import QtQuick
import QtQuick.Shapes
import qs.common

// Rounded background whose outline fills clockwise with percent; negative = no outline
Rectangle {
  id: root
  property real percent: -1
  property color outlineColor: Theme.accent
  readonly property real shownPercent: Math.max(0, Math.min(100, percent))
  property real drawn: shownPercent

  radius: height / 2
  color: Theme.surface
  border.width: percent < 0 ? 0 : outline.strokeWidth
  border.color: Theme.border

  Behavior on drawn {
    NumberAnimation {
      duration: 200
      easing.type: Easing.OutCubic
    }
  }

  Shape {
    anchors.fill: parent
    visible: root.percent >= 0 && root.drawn > 0
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      id: outline
      readonly property real inset: strokeWidth / 2
      readonly property real arc: root.radius - inset
      strokeWidth: 2.5
      strokeColor: root.outlineColor
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      trim.end: root.drawn / 100
      startX: root.radius
      startY: inset

      PathLine { x: root.width - root.radius; y: outline.inset }
      PathArc { x: root.width - root.radius; y: root.height - outline.inset; radiusX: outline.arc; radiusY: outline.arc }
      PathLine { x: root.radius; y: root.height - outline.inset }
      PathArc { x: root.radius; y: outline.inset; radiusX: outline.arc; radiusY: outline.arc }
    }
  }
}
