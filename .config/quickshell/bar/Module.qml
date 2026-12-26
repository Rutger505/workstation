import QtQuick
import qs.common

// Bubble with an icon, optionally text behind it and a percentage as its outline; a circle without text
MouseArea {
  id: root
  property alias icon: icon.text
  property alias text: label.text
  property alias percent: bubble.percent
  property color color: Theme.text
  property alias textColor: label.color
  property string tooltip
  default property alias tooltipData: tip.contentData
  property alias hasTooltip: tip.hasContent

  visible: icon.text !== ""
  implicitWidth: Math.max(height, content.implicitWidth + (label.visible ? 26 : 0))
  implicitHeight: Theme.barHeight
  hoverEnabled: true
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

  Bubble {
    id: bubble
    anchors.fill: parent
    outlineColor: root.color
  }

  Row {
    id: content
    anchors.centerIn: parent
    spacing: 5

    Icon {
      id: icon
      anchors.verticalCenter: parent.verticalCenter
      color: root.color
    }

    Label {
      id: label
      anchors.verticalCenter: parent.verticalCenter
      visible: text !== ""
    }
  }

  Tooltip {
    id: tip
    target: root
    show: root.containsMouse
    text: root.tooltip
  }
}
