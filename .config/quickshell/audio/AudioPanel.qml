import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.common

Scope {
  id: root
  readonly property var outputs: devices(PwNodeType.AudioSink)
  readonly property var inputs: devices(PwNodeType.AudioSource)
  readonly property var playing: ofType(PwNodeType.AudioOutStream)
  // Level meters (wiremix, pavucontrol) capture too
  readonly property var recording: ofType(PwNodeType.AudioInStream).filter(node => node.properties["stream.monitor"] !== "true")
  readonly property var nodes: [...outputs, ...inputs, ...playing, ...recording]
  readonly property var rows: [
    ...section("Output", outputs),
    ...section("Input", inputs),
    ...section("Playing", playing),
    ...section("Recording", recording)
  ]
  property int selected: -1
  readonly property PwNode current: nodes.find(node => node.id === selected) ?? Pipewire.defaultAudioSink ?? nodes[0] ?? null

  function ofType(type: int): var {
    return Pipewire.nodes.values.filter(node => node.type === type).sort((a, b) => a.id - b.id);
  }

  function devices(type: int): var {
    return ofType(type).sort((a, b) => name(a).localeCompare(name(b)));
  }

  function section(header: string, list: var): var {
    return list.length === 0 ? [] : [{ header }, ...list.map(node => ({ node }))];
  }

  function name(node: PwNode): string {
    if (node.isStream)
      return node.properties["application.name"] || node.description || node.name;
    return node.description || node.nickname || node.name;
  }

  function label(node: PwNode): string {
    const media = node.isStream ? node.properties["media.name"] : "";
    return media && media !== name(node) ? `${name(node)}: ${media}` : name(node);
  }

  function isInput(node: PwNode): bool {
    return node.type === PwNodeType.AudioSource || node.type === PwNodeType.AudioInStream;
  }

  function isDefault(node: PwNode): bool {
    return node === Pipewire.defaultAudioSink || node === Pipewire.defaultAudioSource;
  }

  function glyph(node: PwNode): string {
    if (isInput(node))
      return node.audio.muted ? "󰍭" : "󰍬";
    if (node.audio.muted)
      return "󰝟";
    if (node.isStream)
      return "󰎆";
    if (node.name.startsWith("bluez"))
      return "󰋋";
    return node.name.includes("hdmi") ? "󰍹" : "󰓃";
  }

  function move(step: int): void {
    if (nodes.length === 0)
      return;
    const at = nodes.indexOf(current);
    selected = nodes[Math.max(0, Math.min(nodes.length - 1, at + step))].id;
  }

  function makeDefault(node: PwNode): void {
    if (node.type === PwNodeType.AudioSink)
      Pipewire.preferredDefaultAudioSink = node;
    else if (node.type === PwNodeType.AudioSource)
      Pipewire.preferredDefaultAudioSource = node;
  }

  function setVolume(node: PwNode, volume: real): void {
    if (node.ready)
      node.audio.volume = Math.max(0, Math.min(1, volume));
  }

  function stepVolume(node: PwNode, step: int): void {
    setVolume(node, node.audio.volume + step * 0.05);
  }

  function toggleMute(node: PwNode): void {
    if (node.ready)
      node.audio.muted = !node.audio.muted;
  }

  PwObjectTracker {
    objects: Pipewire.nodes.values.filter(node => node.audio !== null)
  }

  // qs ipc call audio toggle
  IpcHandler {
    target: "audio"

    function toggle(): void {
      if (window.visible) {
        window.visible = false;
        return;
      }
      root.selected = -1;
      window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
      window.visible = true;
    }
  }

  FontMetrics {
    id: metrics
    font.family: Theme.font
    font.pixelSize: Theme.menuFontSize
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
    WlrLayershell.namespace: "workstation-audio"
    color: "transparent"
    onVisibleChanged: if (visible) keys.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: window.visible = false
    }

    Panel {
      anchors.centerIn: parent
      width: Math.min(44 * metrics.averageCharacterWidth + 40, window.width * 0.9)
      height: content.implicitHeight + 20

      MouseArea {
        anchors.fill: parent
      }

      Item {
        id: keys
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
            root.move(1);
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
            root.move(-1);
          else if (event.key === Qt.Key_Escape)
            window.visible = false;
          else if (event.key === Qt.Key_W) {
            window.visible = false;
            Quickshell.execDetached(["workstation-launch-or-focus", "--tui", "org.workstation.wiremix", "wiremix"]);
          } else if (!root.current)
            return;
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H)
            root.stepVolume(root.current, -1);
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_L)
            root.stepVolume(root.current, 1);
          else if (event.key === Qt.Key_M)
            root.toggleMute(root.current);
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            root.makeDefault(root.current);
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

        ListView {
          id: list
          readonly property int headerHeight: metrics.height + 12
          readonly property int nodeHeight: 2 * metrics.height + 20
          readonly property int fullHeight: root.rows.reduce((sum, row) => sum + (row.node ? nodeHeight : headerHeight), 0)
          visible: root.rows.length > 0
          width: parent.width
          height: Math.min(fullHeight, window.height * 0.8)
          clip: true
          interactive: false
          model: root.rows
          currentIndex: root.rows.findIndex(row => row.node === root.current)
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

          delegate: Rectangle {
            id: row
            required property var modelData
            readonly property PwNode node: modelData.node ?? null
            readonly property bool selected: node !== null && node === root.current
            width: ListView.view.width
            height: node ? list.nodeHeight : list.headerHeight
            radius: Theme.innerRadius
            color: selected ? Theme.background : "transparent"

            MenuLabel {
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: !row.node
              text: row.modelData.header ?? ""
              color: Theme.accent
              font.bold: true
            }

            MouseArea {
              anchors.fill: parent
              enabled: row.node !== null
              onClicked: {
                root.selected = row.node.id;
                root.makeDefault(row.node);
              }
              onWheel: wheel => {
                root.selected = row.node.id;
                root.stepVolume(row.node, wheel.angleDelta.y > 0 ? 1 : -1);
              }
            }

            MenuLabel {
              id: icon
              x: 16
              y: 6
              width: 2 * Theme.menuFontSize
              visible: row.node !== null
              text: row.node ? root.glyph(row.node) : ""
              color: row.node?.audio.muted ? Theme.muted : row.selected ? Theme.accent : Theme.text

              MouseArea {
                anchors.fill: parent
                onClicked: {
                  root.selected = row.node.id;
                  root.toggleMute(row.node);
                }
              }
            }

            MenuLabel {
              anchors.left: icon.right
              anchors.right: check.left
              anchors.top: icon.top
              visible: row.node !== null
              text: row.node ? root.label(row.node) : ""
              color: row.selected ? Theme.accent : Theme.text
              elide: Text.ElideRight
            }

            MenuLabel {
              id: check
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.top: icon.top
              width: 2 * Theme.menuFontSize
              horizontalAlignment: Text.AlignHCenter
              text: row.node && root.isDefault(row.node) ? "󰄬" : ""
              color: Theme.green
            }

            Item {
              id: volume
              anchors.left: icon.right
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.bottom: parent.bottom
              anchors.bottomMargin: 6
              height: metrics.height
              visible: row.node !== null

              Slider {
                percent: Math.round((row.node?.audio.volume ?? 0) * 100)
                muted: row.node?.audio.muted ?? false
                onMoved: percent => {
                  root.selected = row.node.id;
                  root.setVolume(row.node, percent / 100);
                }
              }
            }
          }
        }

        MenuLabel {
          x: 8
          visible: root.rows.length === 0
          text: "No audio devices"
          color: Theme.muted
        }

        MenuLabel {
          x: 8
          width: parent.width - 16
          text: "←→ volume · m mute · enter default · w wiremix · esc close"
          color: Theme.muted
          font.pixelSize: Math.round(Theme.menuFontSize * 0.85)
          wrapMode: Text.Wrap
        }
      }
    }
  }
}
