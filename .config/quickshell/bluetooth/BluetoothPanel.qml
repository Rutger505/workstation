import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.common

Scope {
  id: root
  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property bool powered: adapter?.enabled ?? false
  readonly property var all: powered ? adapter.devices.values : []
  readonly property var connected: sorted(all.filter(device => device.connected))
  readonly property var paired: sorted(all.filter(device => device.paired && !device.connected))
  // BlueZ falls back to the address as name; nameless devices are mostly BLE noise
  readonly property var available: sorted(all.filter(device => !device.paired && !device.connected && device.deviceName !== ""))
  readonly property var devices: [...connected, ...paired, ...available]
  readonly property var rows: [
    ...section("Connected", connected),
    ...section("Paired", paired),
    { header: "Available" },
    ...(available.length > 0 ? available.map(device => ({ item: device })) : [{ note: adapter?.discovering ? "Scanning…" : "Nothing found" }])
  ]
  property string selected
  readonly property BluetoothDevice current: devices.find(device => device.address === selected) ?? devices[0] ?? null
  property string connecting
  property string status
  // StartDiscovery fails with "Resource Not Ready" while Powered is already true but PowerState not yet "on"
  readonly property bool ready: adapter?.state === BluetoothAdapterState.Enabled
  readonly property bool scan: window.visible && ready
  onScanChanged: if (ready) adapter.discovering = scan

  function sorted(list: var): var {
    return list.sort((a, b) => a.name.localeCompare(b.name));
  }

  function section(header: string, list: var): var {
    return list.length === 0 ? [] : [{ header }, ...list.map(device => ({ item: device }))];
  }

  function move(step: int): void {
    if (devices.length === 0)
      return;
    const at = devices.indexOf(current);
    selected = devices[Math.max(0, Math.min(devices.length - 1, at + step))].address;
  }

  function togglePower(): void {
    if (adapter)
      adapter.enabled = !adapter.enabled;
  }

  function activate(device: BluetoothDevice): void {
    status = "";
    if (device.connected)
      device.disconnect();
    else
      connect(device);
  }

  function connect(device: BluetoothDevice): void {
    if (connector.running)
      return;
    connecting = device.address;
    connector.running = true;
  }

  function forget(device: BluetoothDevice): void {
    if (!device.paired)
      return;
    status = "";
    device.forget();
  }

  function detail(device: BluetoothDevice): string {
    if (device.address === connecting)
      return device.paired ? "connecting…" : "pairing…";
    if (device.state === BluetoothDeviceState.Disconnecting)
      return "disconnecting…";
    if (device.state === BluetoothDeviceState.Connecting)
      return "connecting…";
    return device.batteryAvailable ? Math.round(device.battery * 100) + "%" : "";
  }

  function glyph(icon: string): string {
    if (icon.startsWith("audio"))
      return "󰋋";
    if (icon === "input-keyboard")
      return "󰌌";
    if (icon === "input-mouse")
      return "󰍽";
    if (icon === "input-gaming")
      return "󰊴";
    if (icon === "phone")
      return "󰏲";
    if (icon === "computer")
      return "󰌢";
    return "󰂯";
  }

  function adapterState(): string {
    switch (adapter.state) {
    case BluetoothAdapterState.Enabled:
      return adapter.discovering ? "on, scanning" : "on";
    case BluetoothAdapterState.Enabling:
      return "turning on…";
    case BluetoothAdapterState.Disabling:
      return "turning off…";
    case BluetoothAdapterState.Blocked:
      return "blocked (rfkill)";
    default:
      return "off";
    }
  }

  Process {
    id: connector
    command: ["workstation-bluetooth-connect", root.connecting]
    stdout: StdioCollector {
      id: connectOut
    }
    stderr: StdioCollector {
      id: connectErr
    }
    onExited: code => {
      if (code !== 0) {
        const lines = (connectOut.text + "\n" + connectErr.text).split("\n").map(line => line.trim()).filter(line => line !== "");
        root.status = lines.pop() ?? "Connecting failed";
      }
      root.connecting = "";
    }
  }

  // qs ipc call bluetooth toggle
  IpcHandler {
    target: "bluetooth"

    function toggle(): void {
      window.toggle();
    }
  }

  PanelOverlay {
    id: window
    name: "bluetooth"
    columns: 38
    onOpening: {
      root.status = "";
      root.selected = "";
    }
    onKeyPressed: event => {
      const ctrl = event.modifiers & Qt.ControlModifier;
      if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
        root.move(1);
      else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
        root.move(-1);
      else if (event.key === Qt.Key_P && !ctrl)
        root.togglePower();
      else if ((event.key === Qt.Key_D && !ctrl || event.key === Qt.Key_Delete) && root.current)
        root.forget(root.current);
      else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.current)
        root.activate(root.current);
      else
        return;
      event.accepted = true;
    }

    Rectangle {
      width: parent.width
      height: window.metrics.height + 12
      radius: Theme.innerRadius
      color: "transparent"

      MenuLabel {
        x: 8
        width: parent.width - 16
        anchors.verticalCenter: parent.verticalCenter
        text: root.adapter ? "󰂯 " + root.adapter.name : "No Bluetooth adapter"
        color: root.adapter ? Theme.text : Theme.muted
        elide: Text.ElideRight
      }

      MenuLabel {
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        visible: root.adapter !== null
        text: root.adapter ? root.adapterState() : ""
        color: root.powered ? Theme.green : Theme.muted
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.togglePower()
      }
    }

    PanelList {
      visible: root.powered
      rows: root.rows
      currentRow: root.rows.findIndex(row => row.item && row.item === root.current)
      rowHeight: window.metrics.height + 12
      label: device => root.glyph(device.icon) + "  " + device.name
      detail: root.detail
      onActivated: device => {
        root.selected = device.address;
        root.activate(device);
      }
      onMoved: step => root.move(step)
    }

    MenuLabel {
      x: 8
      width: parent.width - 16
      visible: root.adapter !== null && !root.powered
      text: "Turned off"
      color: Theme.muted
    }

    MenuLabel {
      x: 8
      width: parent.width - 16
      visible: root.status !== ""
      text: root.status
      color: Theme.red
      wrapMode: Text.Wrap
    }

    HintLabel {
      visible: root.adapter !== null
      text: "enter (dis)connect/pair · d forget · p power · esc close"
    }
  }
}
