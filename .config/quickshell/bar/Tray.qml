import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.common

Row {
  visible: SystemTray.items.values.length > 0
  Layout.alignment: Qt.AlignVCenter
  leftPadding: 8
  rightPadding: 8
  spacing: 8

  Repeater {
    model: SystemTray.items

    MouseArea {
      id: item
      required property SystemTrayItem modelData

      implicitWidth: Theme.fontSize + 3
      implicitHeight: Theme.fontSize + 3
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
          modelData.secondaryActivate();
        } else if (mouse.button === Qt.LeftButton && !modelData.onlyMenu) {
          modelData.activate();
        } else if (modelData.hasMenu) {
          const pos = mapToItem(null, 0, height);
          modelData.display(QsWindow.window, pos.x, pos.y);
        }
      }

      IconImage {
        anchors.fill: parent
        source: item.modelData.icon
      }

      Tooltip {
        target: item
        show: item.containsMouse
        text: item.modelData.tooltipTitle || item.modelData.title
      }
    }
  }
}
