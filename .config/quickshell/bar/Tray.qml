import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.common

Bubble {
  visible: SystemTray.items.values.length > 0
  implicitWidth: icons.implicitWidth + 26
  implicitHeight: Theme.barHeight

  Row {
    id: icons
    anchors.centerIn: parent
    spacing: 10

    Repeater {
      model: SystemTray.items

      MouseArea {
        id: item
        required property SystemTrayItem modelData

        implicitWidth: Theme.barIconSize
        implicitHeight: Theme.barIconSize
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
}
