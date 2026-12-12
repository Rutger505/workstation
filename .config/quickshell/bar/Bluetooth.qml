import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.common

Module {
  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property var connected: adapter ? adapter.devices.values.filter(d => d.connected) : []

  text: !adapter ? "" : !adapter.enabled ? "󰂲" : connected.length > 0 ? "󰂱 " + connected.length : "󰂯"
  color: adapter?.enabled ? Theme.text : Theme.muted
  tooltip: connected.length > 0 ? connected.map(d => d.name).join("\n") : adapter?.name ?? ""
  onClicked: Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.bluetui", "bluetui"])
}
