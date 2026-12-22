import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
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
    ...(networks.some(network => !known(network)) ? networks.filter(network => !known(network)).map(network => ({ network })) : [{ note: wifi.scanning ? "Scanning…" : "Nothing else found" }])
  ]
  readonly property var current: networks.find(network => network.path === selected) ?? networks[0] ?? null
  readonly property var active: wifi.networks.find(network => network.state !== "") ?? null

  // Connected but not saved yet: iwd only saves a network once it worked
  function known(network: var): bool {
    return network.known || network.state !== "";
  }

  function section(header: string, list: var): var {
    return list.length === 0 ? [] : [{ header }, ...list.map(network => ({ network }))];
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
    send({ do: network.state === "connected" ? "disconnect" : "connect", path: network.path });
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

  function hide(): void {
    window.visible = false;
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
      if (window.visible) {
        root.hide();
        return;
      }
      root.wifi = { available: false, powered: false, scanning: false, networks: [] };
      root.stats = null;
      root.form = null;
      root.error = "";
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
    WlrLayershell.namespace: "workstation-wifi"
    color: "transparent"
    onVisibleChanged: if (visible) keys.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: root.hide()
    }

    Rectangle {
      anchors.centerIn: parent
      width: Math.min(60 * metrics.averageCharacterWidth + 40, window.width * 0.6)
      height: content.implicitHeight + 20
      radius: 8
      color: Theme.surface
      border.width: 2
      border.color: Theme.accent

      MouseArea {
        anchors.fill: parent
      }

      Item {
        id: keys
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape)
            root.hide();
          else if (event.key === Qt.Key_P)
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
      }

      Column {
        id: content
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 6

        Item {
          width: parent.width
          height: metrics.height + 12

          Label {
            x: 8
            width: parent.width - address.width - 32
            anchors.verticalCenter: parent.verticalCenter
            text: root.stats ? root.title() : ""
            color: root.stats?.interface ? Theme.text : Theme.muted
            elide: Text.ElideRight
          }

          Label {
            id: address
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.stats?.address ?? ""
            color: Theme.muted
          }
        }

        Row {
          x: 8
          width: parent.width - 16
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
              width: parent.width / 4

              Label {
                text: parent.modelData.name
                color: Theme.muted
                font.pixelSize: Math.round(Theme.fontSize * 0.85)
              }

              Label {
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
          onActiveChanged: if (!active) keys.forceActiveFocus()
        }

        ListView {
          id: list
          visible: root.listed && root.form === null
          width: parent.width
          height: Math.min(root.rows.length, 14) * (metrics.height + 12)
          clip: true
          interactive: false
          model: root.rows
          currentIndex: root.rows.findIndex(row => row.network && row.network.path === root.current?.path)
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

          delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var network: modelData.network ?? null
            readonly property bool selected: network !== null && network.path === root.current?.path
            width: ListView.view.width
            height: metrics.height + 12
            radius: 4
            color: selected ? Theme.accent : "transparent"

            Label {
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: !row.network
              text: row.modelData.header ?? row.modelData.note ?? ""
              color: row.modelData.header ? Theme.accent : Theme.muted
              font.bold: !!row.modelData.header
            }

            Label {
              x: 16
              width: parent.width - x - detailLabel.width - 16
              anchors.verticalCenter: parent.verticalCenter
              visible: row.network !== null
              text: row.network ? root.glyph(row.network.signal) + "  " + row.network.ssid : ""
              color: row.selected ? Theme.background : Theme.text
              elide: Text.ElideRight
            }

            Label {
              id: detailLabel
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: row.network !== null
              text: row.network ? root.detail(row.network) : ""
              color: row.selected ? Theme.background : Theme.muted
            }

            MouseArea {
              anchors.fill: parent
              enabled: row.network !== null
              onClicked: {
                root.selected = row.network.path;
                root.activate(row.network);
              }
              onWheel: wheel => root.move(wheel.angleDelta.y > 0 ? -1 : 1)
            }
          }
        }

        Label {
          x: 8
          width: parent.width - 16
          visible: text !== ""
          text: root.error
          color: Theme.red
          wrapMode: Text.Wrap
        }

        Label {
          x: 8
          width: parent.width - 16
          text: root.form ? "enter connect · tab next field · esc cancel"
            : root.listed ? "enter (dis)connect · d forget · h hidden · r scan · p power · esc close"
            : root.wifi.available && !root.ethernet ? "p power · esc close" : "esc close"
          color: Theme.muted
          font.pixelSize: Math.round(Theme.fontSize * 0.85)
          elide: Text.ElideRight
        }
      }
    }
  }
}
