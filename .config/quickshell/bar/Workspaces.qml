import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common

// Persistent workspaces (hypr/monitors.lua) keep empty ones up to the highest used one listed
Row {
  id: root
  required property ShellScreen screen
  readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

  leftPadding: 1
  spacing: 2

  Repeater {
    model: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === root.monitor).sort((a, b) => a.id - b.id)

    MouseArea {
      id: button
      required property HyprlandWorkspace modelData

      implicitWidth: label.implicitWidth + 14
      implicitHeight: Theme.fontSize + 7
      hoverEnabled: true
      onClicked: modelData.activate()

      Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: button.modelData.active ? Theme.accent : button.containsMouse ? Theme.border : "transparent"
      }

      Label {
        id: label
        anchors.centerIn: parent
        text: button.modelData.name
        color: button.modelData.active ? Theme.background : button.modelData.urgent ? Theme.red : button.modelData.toplevels.values.length === 0 ? Theme.muted : Theme.text
      }
    }
  }
}
