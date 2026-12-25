import QtQuick
import qs.common

// options: [{ value, text }]; cursor outlines an option that isn't applied yet
Row {
  id: root
  property var options: []
  property string value
  property string cursor: value
  signal picked(string value)

  anchors.right: parent.right
  anchors.verticalCenter: parent.verticalCenter
  spacing: 4

  Repeater {
    model: root.options

    Rectangle {
      id: option
      required property var modelData
      readonly property bool active: modelData.value === root.value
      width: text.implicitWidth + 14
      height: text.implicitHeight + 5
      radius: Theme.innerRadius
      color: active ? Theme.accent : "transparent"
      border.width: 1
      border.color: active || modelData.value === root.cursor ? Theme.accent : Theme.border

      MenuLabel {
        id: text
        anchors.centerIn: parent
        text: option.modelData.text
        color: option.active ? Theme.background : Theme.text
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.picked(option.modelData.value)
      }
    }
  }
}
