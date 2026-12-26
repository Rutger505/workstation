import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// Shows what bin/workstation-wifi reports and sends it the actions
Scope {
  id: root
  property var wifi: ({ available: false, powered: false, scanning: false, networks: [] })
  property var stats: null
  property var form: null
  property string error
  property string selected

  readonly property bool ethernet: stats?.ethernet ?? false
  readonly property bool listed: wifi.powered && !ethernet
  readonly property var networks: [...wifi.networks.filter(network => known(network)), ...wifi.networks.filter(network => !known(network))]
  readonly property var rows: [
    ...section("Known", networks.filter(network => known(network))),
    { header: "Available" },
    ...(networks.some(network => !known(network)) ? networks.filter(network => !known(network)).map(network => ({ item: network })) : [{ note: wifi.scanning ? "Scanning…" : "Nothing else found" }])
  ]
  readonly property var current: networks.find(network => network.path === selected) ?? networks[0] ?? null
  readonly property var active: wifi.networks.find(network => network.state !== "") ?? null

  // Connected but not saved yet: iwd only saves a network once it worked
  function known(network: var): bool {
    return network.known || network.state !== "";
  }

  function section(header: string, list: var): var {
    return list.length === 0 ? [] : [{ header }, ...list.map(network => ({ item: network }))];
  }

  function send(command: var): void {
    backend.write(JSON.stringify(command) + "\n");
  }

  function move(step: int): void {
    if (networks.length === 0)
      return;
    const at = networks.findIndex(network => network.path === current.path);
    selected = networks[Math.max(0, Math.min(networks.length - 1, at + step))].path;
  }

  function activate(network: var): void {
    send({ do: network.state === "" ? "connect" : "disconnect", path: network.path });
  }

  function glyph(signal: int): string {
    return signal >= 75 ? "󰤨" : signal >= 50 ? "󰤥" : signal >= 25 ? "󰤢" : "󰤟";
  }

  function detail(network: var): string {
    const type = { open: "open", "8021x": "enterprise", wep: "WEP" }[network.type];
    return [network.state, type, network.signal + "%"].filter(part => part).join(" · ");
  }

  function title(): string {
    if (ethernet)
      return "󰈀  Ethernet";
    if (active)
      return glyph(active.signal) + "  " + active.ssid;
    if (!wifi.available)
      return "󰤮  No WiFi adapter";
    return wifi.powered ? "󰤯  Not connected" : "󰤮  WiFi off";
  }

  function rate(bits: real): string {
    return bits >= 1e6 ? (bits / 1e6).toFixed(1) + " Mbit/s" : Math.round(bits / 1e3) + " kbit/s";
  }

  Process {
    id: backend
    command: ["workstation-wifi"]
    running: window.visible
    stdinEnabled: true
    stdout: SplitParser {
      onRead: line => Object.assign(root, JSON.parse(line))
    }
    stderr: StdioCollector {
      id: backendErrors
    }
    onExited: code => {
      if (window.visible)
        root.error = backendErrors.text.trim().split("\n").pop() || "workstation-wifi stopped (" + code + ")";
    }
  }

  // qs ipc call wifi toggle
  IpcHandler {
    target: "wifi"

    function toggle(): void {
      window.toggle();
    }
  }

  PanelOverlay {
    id: window
    name: "wifi"
    columns: 46
    onOpening: {
      root.wifi = { available: false, powered: false, scanning: false, networks: [] };
      root.stats = null;
      root.form = null;
      root.error = "";
      root.selected = "";
    }
    onKeyPressed: event => {
      if (event.key === Qt.Key_P)
        root.send({ do: "power" });
      else if (!root.listed)
        return;
      else if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
        root.move(1);
      else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
        root.move(-1);
      else if (event.key === Qt.Key_R)
        root.send({ do: "scan" });
      else if (event.key === Qt.Key_H)
        root.send({ do: "hidden" });
      else if ((event.key === Qt.Key_D || event.key === Qt.Key_Delete) && root.current?.known)
        root.send({ do: "forget", path: root.current.path });
      else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.current)
        root.activate(root.current);
      else
        return;
      event.accepted = true;
    }

    Item {
      width: parent.width
      height: window.metrics.height + 12

      MenuLabel {
        x: 8
        width: parent.width - address.width - 32
        anchors.verticalCenter: parent.verticalCenter
        text: root.stats ? root.title() : ""
        color: root.stats?.interface ? Theme.text : Theme.muted
        elide: Text.ElideRight
      }

      MenuLabel {
        id: address
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: root.stats?.address ?? ""
        color: Theme.muted
      }
    }

    Grid {
      x: 8
      width: parent.width - 16
      columns: 2
      rowSpacing: 6
      visible: !!root.stats?.interface

      Repeater {
        model: [
          { name: "Ping", value: typeof root.stats?.ping === "number" ? Math.round(root.stats.ping) + " ms" : "–" },
          { name: "Packet loss", value: typeof root.stats?.loss === "number" ? root.stats.loss + "%" : "–", bad: root.stats?.loss > 0 },
          { name: "Download", value: root.rate(root.stats?.down ?? 0) },
          { name: "Upload", value: root.rate(root.stats?.up ?? 0) }
        ]

        Column {
          required property var modelData
          width: parent.width / 2

          MenuLabel {
            text: parent.modelData.name
            color: Theme.muted
            font.pixelSize: Math.round(Theme.menuFontSize * 0.85)
          }

          MenuLabel {
            text: parent.modelData.value
            color: parent.modelData.bad ? Theme.red : Theme.text
          }
        }
      }
    }

    Loader {
      width: parent.width
      active: root.form !== null
      visible: active
      focus: true
      sourceComponent: WifiForm {
        focus: true
        form: root.form
        onSubmitted: values => root.send({ do: "answer", values })
        onCancelled: root.send({ do: "cancel" })
      }
      onActiveChanged: if (!active) window.input.forceActiveFocus()
    }

    PanelList {
      visible: root.listed && root.form === null
      rows: root.rows
      currentRow: root.rows.findIndex(row => row.item && row.item.path === root.current?.path)
      rowHeight: window.metrics.height + 12
      label: network => root.glyph(network.signal) + "  " + network.ssid
      detail: root.detail
      onActivated: network => {
        root.selected = network.path;
        root.activate(network);
      }
      onMoved: step => root.move(step)
    }

    MenuLabel {
      x: 8
      width: parent.width - 16
      visible: text !== ""
      text: root.error
      color: Theme.red
      wrapMode: Text.Wrap
    }

    HintLabel {
      text: root.form ? "enter connect · tab next field · esc cancel"
        : root.listed ? "enter (dis)connect · d forget · h hidden · r scan · p power · esc close"
        : root.wifi.available && !root.ethernet ? "p power · esc close" : "esc close"
    }
  }
}
