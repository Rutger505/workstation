pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  readonly property Script claude: Script {
    command: ["workstation-claude-usage"]
    interval: 300
  }
  readonly property Script tailscale: Script {
    command: ["workstation-tailscale-status"]
    interval: 15
  }
  readonly property Script desktop: Script {
    command: ["workstation-desktop-status"]
    interval: 15
  }
  readonly property Script phone: Script {
    command: ["workstation-connect-status"]
    stream: true
  }
  readonly property Script network: Script {
    command: ["workstation-network"]
    interval: 5
  }
  readonly property Script idle: Script {
    command: ["workstation-idle-toggle", "status"]
  }
  readonly property Script battery: Script {
    command: ["workstation-battery"]
    interval: 30
  }

  // qs ipc call bar refresh idle
  IpcHandler {
    target: "bar"

    function refresh(name: string): void {
      root[name].refresh();
    }
  }
}
