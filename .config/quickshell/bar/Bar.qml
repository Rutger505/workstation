import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

Variants {
  model: Quickshell.screens

  PanelWindow {
    id: bar
    required property ShellScreen modelData

    screen: modelData
    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 26
    color: Theme.background

    Rectangle {
      anchors.bottom: parent.bottom
      width: parent.width
      height: 1
      color: Theme.border
    }

    Workspaces {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      screen: bar.modelData
    }

    Clock {
      anchors.centerIn: parent
      height: parent.height
    }

    RowLayout {
      anchors.right: parent.right
      height: parent.height
      spacing: 0

      Media {}
      Tray {}
      ScriptModule {
        script: Status.claude
        colors: ({ high: Theme.yellow })
      }
      ScriptModule {
        script: Status.tailscale
        colors: ({ off: Theme.muted })
      }
      ScriptModule {
        script: Status.desktop
        colors: ({ on: Theme.red, off: Theme.muted })
      }
      ScriptModule {
        script: Status.phone
        onClicked: mouse => {
          if (mouse.button === Qt.LeftButton)
            Quickshell.execDetached(["workstation-connect", "menu"]);
        }
      }
      ScriptModule {
        script: Status.network
        colors: ({ disconnected: Theme.muted })
        onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.impala", "impala"])
      }
      Bluetooth {}
      Module {
        text: "󰍛 " + SystemStats.cpu + "%"
        onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
      }
      Module {
        text: "󰘚 " + SystemStats.memory + "%"
        tooltip: SystemStats.memoryUsed.toFixed(1) + " / " + SystemStats.memoryTotal.toFixed(1) + " GiB"
        onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
      }
      ScriptModule {
        script: Status.idle
        color: Theme.yellow
        onClicked: Quickshell.execDetached(["workstation-idle-toggle"])
      }
      ScriptModule {
        script: Status.battery
        colors: ({ low: Theme.yellow, critical: Theme.red })
        onClicked: Quickshell.execDetached(["workstation-battery-menu"])
      }
    }
  }
}
