import QtQuick
import qs.common

// The font gives every icon the advance of one character, so wide ones are centered by their ink
Item {
  id: root
  property alias text: label.text
  property alias color: label.color

  implicitWidth: Theme.barIconSize + 1
  implicitHeight: label.implicitHeight

  Label {
    id: label
    x: Math.round((root.width - metrics.tightBoundingRect.width) / 2 - metrics.tightBoundingRect.x)
    font.pixelSize: Theme.barIconSize
  }

  TextMetrics {
    id: metrics
    font: label.font
    text: label.text
  }
}
