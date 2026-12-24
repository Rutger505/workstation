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
    implicitHeight: Theme.barHeight
    color: "transparent"

    Island {
      anchors.left: parent.left
      flushLeft: true
      anchors.top: parent.top

      Workspaces {}
    }

    Island {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top

      Clock {}
    }

    RowLayout {
      anchors.right: parent.right
      anchors.top: parent.top
      spacing: 0

      Island {
        Tray {}
        ScriptModule {
          script: Status.claude
          colors: ({ high: Theme.yellow })
        }
      }

      Island {
        ScriptModule {
          script: Status.idle
          color: Theme.yellow
          onClicked: Quickshell.execDetached(["workstation-idle-toggle"])
        }
        ScriptModule {
          script: Status.phone
          colors: ({
              "not-paired": Theme.red,
              "service-missing": Theme.red,
              "tailscale-paused": Theme.red,
              "kde-disconnected": Theme.red,
              nophone: Theme.muted,
              down: Theme.muted
            })
          onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
              Quickshell.execDetached(["workstation-connect", "menu"]);
          }
        }
        ScriptModule {
          script: Status.desktop
          colors: ({ on: Theme.red, off: Theme.muted })
        }
        ScriptModule {
          script: Status.tailscale
          colors: ({ off: Theme.muted })
        }
        Audio {}
        Bluetooth {}
        ScriptModule {
          script: Status.network
          colors: ({ disconnected: Theme.muted })
          onClicked: Quickshell.execDetached(["qs", "ipc", "call", "wifi", "toggle"])
        }
      }

      Island {
        flushRight: true

        ScriptModule {
          script: Status.battery
          colors: ({ low: Theme.yellow, critical: Theme.red })
          onClicked: Quickshell.execDetached(["workstation-battery-menu"])
        }
        Module {
          text: "󰘚 " + SystemStats.memory + "%"
          tooltip: SystemStats.memoryUsed.toFixed(1) + " / " + SystemStats.memoryTotal.toFixed(1) + " GiB"
          onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
        }
        Module {
          text: "󰍛 " + SystemStats.cpu + "%"
          onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
        }
      }
    }
  }
}
