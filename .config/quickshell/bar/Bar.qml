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
    implicitHeight: 36
    color: "transparent"

    Island {
      anchors.left: parent.left
      anchors.leftMargin: 8
      anchors.bottom: parent.bottom

      Workspaces {
        screen: bar.modelData
      }
    }

    Island {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom

      Clock {}
    }

    RowLayout {
      anchors.right: parent.right
      anchors.rightMargin: 8
      anchors.bottom: parent.bottom
      spacing: 0

      Island {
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
          script: Status.battery
          colors: ({ low: Theme.yellow, critical: Theme.red })
          onClicked: Quickshell.execDetached(["workstation-battery-menu"])
        }
      }

      Island {
        ScriptModule {
          script: Status.network
          colors: ({ disconnected: Theme.muted })
          onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.impala", "impala"])
        }
        Bluetooth {}
        Audio {}
        ScriptModule {
          script: Status.tailscale
          colors: ({ off: Theme.muted })
        }
        ScriptModule {
          script: Status.phone
          onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
              Quickshell.execDetached(["workstation-connect", "menu"]);
          }
        }
        ScriptModule {
          script: Status.idle
          color: Theme.yellow
          onClicked: Quickshell.execDetached(["workstation-idle-toggle"])
        }
        Tray {}
      }

      Island {
        Discord {}
        ScriptModule {
          script: Status.desktop
          colors: ({ on: Theme.red, off: Theme.muted })
        }
        Media {}
        ScriptModule {
          script: Status.claude
          colors: ({ high: Theme.yellow })
        }
      }
    }
  }
}
