import QtQuick
import Quickshell.Hyprland
import qs.common

// All screens' workspaces, only the focused one highlighted.
// Persistent workspaces (hypr/monitors.lua) keep empty ones up to the highest used one listed
Row {
  spacing: Theme.barSpacing

  Repeater {
    model: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)

    MouseArea {
      id: button
      required property HyprlandWorkspace modelData
      readonly property bool highlighted: modelData.focused || modelData.urgent

      implicitWidth: Theme.barWorkspaceSize + (modelData.focused ? 8 : 0)
      implicitHeight: Theme.barHeight
      hoverEnabled: true
      onClicked: modelData.activate()

      Bubble {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Theme.barWorkspaceSize
        color: button.modelData.focused ? Theme.accent : button.modelData.urgent ? Theme.red : button.containsMouse ? Theme.border : Theme.surface
      }

      Label {
        anchors.centerIn: parent
        text: button.modelData.name
        color: button.highlighted ? Theme.background : button.modelData.toplevels.values.length === 0 ? Theme.muted : Theme.text
        font.bold: button.highlighted
      }
    }
  }
}
