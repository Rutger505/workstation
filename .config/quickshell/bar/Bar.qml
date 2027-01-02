import QtQuick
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
    implicitHeight: Theme.barTopMargin + Theme.barHeight
    color: "transparent"

    Item {
      anchors.fill: parent
      anchors.topMargin: Theme.barTopMargin
      anchors.leftMargin: Theme.barMargin
      anchors.rightMargin: Theme.barMargin

      Workspaces {}

      Clock {
        anchors.horizontalCenter: parent.horizontalCenter
      }

      Row {
        anchors.right: parent.right
        spacing: Theme.barSpacing

        Tray {}
        ScriptModule {
          script: Status.claude
          tint: Theme.magenta
          colors: ({ loggedout: Theme.red, high: Theme.yellow })
          onClicked: {
            if (script.classes.includes("loggedout"))
              Quickshell.execDetached(["uwsm", "app", "--", "ghostty", "-e", "claude", "auth", "login"]);
          }
        }
        ScriptModule {
          script: Status.idle
          tint: Theme.yellow
          onClicked: Quickshell.execDetached(["workstation-idle-toggle"])
        }
        ScriptModule {
          script: Status.phone
          tint: Theme.green
          colors: ({
              warning: Theme.red,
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
          tint: Theme.cyan
          colors: ({ off: Theme.muted })
        }
        Audio {}
        Bluetooth {}
        ScriptModule {
          script: Status.network
          tint: Theme.cyan
          colors: ({ disconnected: Theme.muted })
          onClicked: Quickshell.execDetached(["qs", "ipc", "call", "wifi", "toggle"])
        }
        ScriptModule {
          script: Status.battery
          tint: Theme.green
          colors: ({ low: Theme.yellow, critical: Theme.red })
          onClicked: Quickshell.execDetached(["workstation-battery-menu"])
        }
        Module {
          icon: "󰘚"
          text: SystemStats.memory + "%"
          percent: SystemStats.memory
          color: Theme.yellow
          tooltip: SystemStats.memoryUsed.toFixed(1) + " / " + SystemStats.memoryTotal.toFixed(1) + " GiB"
          onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
        }
        Module {
          icon: "󰍛"
          text: SystemStats.cpu + "%"
          percent: SystemStats.cpu
          color: Theme.yellow
          onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.btop", "btop"])
        }
      }
    }
  }
}
