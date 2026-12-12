import QtQuick
import Quickshell

PopupWindow {
  id: root
  required property Item target
  property bool show
  property string text
  property bool hasContent: text !== ""
  default property alias contentData: content.data

  visible: show && hasContent
  anchor.item: target
  anchor.edges: Edges.Bottom
  anchor.gravity: Edges.Bottom
  anchor.margins.top: 4
  implicitWidth: frame.implicitWidth
  implicitHeight: frame.implicitHeight
  color: "transparent"

  Rectangle {
    id: frame
    implicitWidth: content.implicitWidth + 16
    implicitHeight: content.implicitHeight + 12
    color: Theme.surface
    border.color: Theme.border
    radius: 6

    Column {
      id: content
      anchors.centerIn: parent
      spacing: 4

      Label {
        visible: root.text !== ""
        text: root.text
      }
    }
  }
}
