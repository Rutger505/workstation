import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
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
    ...(available.length > 0 ? available.map(device => ({ device })) : [{ note: adapter?.discovering ? "Scanning…" : "Nothing found" }])
  ]
  property string selected
  readonly property BluetoothDevice current: devices.find(device => device.address === selected) ?? devices[0] ?? null
  property BluetoothDevice pairing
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
    return list.length === 0 ? [] : [{ header }, ...list.map(device => ({ device }))];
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
    else if (device.paired)
      connect(device);
    else if (!device.pairing) {
      pairing = device;
      device.pair();
    }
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
    if (device.pairing)
      return "pairing…";
    if (device.address === connecting)
      return "connecting…";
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

  Connections {
    target: root.pairing

    function onPairedChanged(): void {
      const device = root.pairing;
      if (!device.paired)
        return;
      root.pairing = null;
      device.trusted = true;
      root.connect(device);
    }

    function onPairingChanged(): void {
      if (root.pairing.pairing || root.pairing.paired)
        return;
      root.status = "Pairing " + root.pairing.name + " failed";
      root.pairing = null;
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
      if (window.visible) {
        window.visible = false;
        return;
      }
      root.status = "";
      root.selected = "";
      window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
      window.visible = true;
    }
  }

  FontMetrics {
    id: metrics
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
  }

  PanelWindow {
    id: window
    visible: false
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "workstation-bluetooth"
    color: "transparent"
    onVisibleChanged: if (visible) keys.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: window.visible = false
    }

    Panel {
      anchors.centerIn: parent
      width: Math.min(44 * metrics.averageCharacterWidth + 40, window.width * 0.6)
      height: content.implicitHeight + 20

      MouseArea {
        anchors.fill: parent
      }

      Item {
        id: keys
        Keys.onPressed: event => {
          const ctrl = event.modifiers & Qt.ControlModifier;
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
            root.move(1);
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
            root.move(-1);
          else if (event.key === Qt.Key_Escape)
            window.visible = false;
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
      }

      Column {
        id: content
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 6

        Rectangle {
          width: parent.width
          height: metrics.height + 12
          radius: Theme.innerRadius
          color: "transparent"

          Label {
            x: 8
            width: parent.width - 16
            anchors.verticalCenter: parent.verticalCenter
            text: root.adapter ? "󰂯 " + root.adapter.name : "No Bluetooth adapter"
            color: root.adapter ? Theme.text : Theme.muted
            elide: Text.ElideRight
          }

          Label {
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

        ListView {
          id: list
          visible: root.powered
          width: parent.width
          height: Math.min(root.rows.length, 14) * (metrics.height + 12)
          clip: true
          interactive: false
          model: root.rows
          currentIndex: root.rows.findIndex(row => row.device === root.current)
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

          delegate: Rectangle {
            id: row
            required property var modelData
            readonly property BluetoothDevice device: modelData.device ?? null
            readonly property bool selected: device !== null && device === root.current
            width: ListView.view.width
            height: metrics.height + 12
            radius: Theme.innerRadius
            color: selected ? Theme.accent : "transparent"

            Label {
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: !row.device
              text: row.modelData.header ?? row.modelData.note ?? ""
              color: row.modelData.header ? Theme.accent : Theme.muted
              font.bold: !!row.modelData.header
            }

            Label {
              x: 16
              width: parent.width - x - detailLabel.width - 16
              anchors.verticalCenter: parent.verticalCenter
              visible: row.device !== null
              text: row.device ? root.glyph(row.device.icon) + "  " + row.device.name : ""
              color: row.selected ? Theme.background : Theme.text
              elide: Text.ElideRight
            }

            Label {
              id: detailLabel
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: row.device !== null
              text: row.device ? root.detail(row.device) : ""
              color: row.selected ? Theme.background : Theme.muted
            }

            MouseArea {
              anchors.fill: parent
              enabled: row.device !== null
              onClicked: {
                root.selected = row.device.address;
                root.activate(row.device);
              }
              onWheel: wheel => root.move(wheel.angleDelta.y > 0 ? -1 : 1)
            }
          }
        }

        Label {
          x: 8
          width: parent.width - 16
          visible: root.adapter !== null && !root.powered
          text: "Turned off"
          color: Theme.muted
        }

        Label {
          x: 8
          width: parent.width - 16
          visible: root.status !== ""
          text: root.status
          color: Theme.red
          wrapMode: Text.Wrap
        }

        Label {
          x: 8
          width: parent.width - 16
          visible: root.adapter !== null
          text: "enter (dis)connect/pair · d forget · p power"
          color: Theme.muted
          font.pixelSize: Math.round(Theme.fontSize * 0.85)
          elide: Text.ElideRight
        }
      }
    }
  }
}
