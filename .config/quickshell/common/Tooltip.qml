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

  Panel {
    id: frame
    implicitWidth: content.implicitWidth + 16
    implicitHeight: content.implicitHeight + 12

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
