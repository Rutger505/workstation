import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.common

Module {
  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property var connected: adapter ? adapter.devices.values.filter(d => d.connected) : []

  icon: !adapter ? "" : !adapter.enabled ? "󰂲" : connected.length > 0 ? "󰂱" : "󰂯"
  text: connected.length > 0 ? connected.length : ""
  color: adapter?.enabled ? Theme.magenta : Theme.muted
  tooltip: connected.length > 0 ? connected.map(d => d.name).join("\n") : adapter?.name ?? ""
  onClicked: Quickshell.execDetached(["qs", "ipc", "call", "bluetooth", "toggle"])
}
