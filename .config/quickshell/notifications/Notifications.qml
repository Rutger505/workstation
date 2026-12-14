import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

Scope {
  id: root
  readonly property int maxVisible: 5
  readonly property var newestFirst: [...server.trackedNotifications.values].reverse()

  NotificationServer {
    id: server
    keepOnReload: true
    actionsSupported: true
    bodyMarkupSupported: true
    imageSupported: true
    onNotification: notification => notification.tracked = true
  }

  PanelWindow {
    visible: root.newestFirst.length > 0
    screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null
    anchors.top: true
    anchors.right: true
    margins.top: 10
    margins.right: 10
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    implicitWidth: 360
    implicitHeight: popups.implicitHeight
    color: "transparent"

    Column {
      id: popups
      width: parent.width
      spacing: 10

      Repeater {
        model: ScriptModel {
          values: root.newestFirst.slice(0, root.maxVisible)
        }

        NotificationPopup {}
      }

      NotificationPopup {
        modelData: null
        visible: hidden > 0
        readonly property int hidden: root.newestFirst.length - root.maxVisible
        summary: `(${hidden} more)`
      }
    }
  }

  // qs ipc call notifications dismiss
  IpcHandler {
    target: "notifications"

    function dismiss(): void {
      root.newestFirst[0]?.dismiss();
    }

    function dismissAll(): void {
      for (const notification of root.newestFirst)
        notification.dismiss();
    }
  }
}
