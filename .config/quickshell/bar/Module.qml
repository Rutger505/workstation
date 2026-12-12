import QtQuick
import QtQuick.Layouts
import qs.common

MouseArea {
  id: root
  property alias text: label.text
  property alias color: label.color
  property string tooltip
  default property alias tooltipData: tip.contentData
  property alias hasTooltip: tip.hasContent

  visible: text !== ""
  implicitWidth: label.implicitWidth + 16
  implicitHeight: label.implicitHeight
  Layout.fillHeight: true
  hoverEnabled: true
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

  Label {
    id: label
    anchors.centerIn: parent
  }

  Tooltip {
    id: tip
    target: root
    show: root.containsMouse
    text: root.tooltip
  }
}
