import QtQuick
import Quickshell.Hyprland
import qs.common

// All screens' workspaces: filled = focused, outlined = showing on an unfocused screen.
// Persistent workspaces (hypr/monitors.lua) keep empty ones up to the highest used one listed
Row {
  leftPadding: 1
  spacing: 2

  Repeater {
    model: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)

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
        color: button.modelData.focused ? Theme.accent : button.containsMouse ? Theme.border : "transparent"
        border.width: button.modelData.active ? 1 : 0
        border.color: Theme.accent
      }

      Label {
        id: label
        anchors.centerIn: parent
        text: button.modelData.name
        color: button.modelData.focused ? Theme.background : button.modelData.urgent ? Theme.red : button.modelData.toplevels.values.length === 0 ? Theme.muted : Theme.text
      }
    }
  }
}
