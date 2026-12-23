import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.common

Scope {
  id: root
  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property PwNode source: Pipewire.defaultAudioSource
  property string icon
  property real value
  property bool muted

  function show(icon: string, value: real, muted: bool): void {
    root.icon = icon;
    root.value = value;
    root.muted = muted;
    window.visible = true;
    hide.restart();
  }

  function showSink(): void {
    const volume = sink.audio.volume;
    show(sink.audio.muted ? "󰝟" : volume < 0.34 ? "󰕿" : volume < 0.67 ? "󰖀" : "󰕾", volume, sink.audio.muted);
  }

  function showSource(): void {
    show(source.audio.muted ? "󰍭" : "󰍬", source.audio.volume, source.audio.muted);
  }

  PwObjectTracker {
    objects: [root.sink, root.source]
  }

  // Changes before ready are the initial values, not a volume change
  Connections {
    target: root.sink?.ready ? root.sink.audio : null

    function onVolumesChanged() { root.showSink(); }
    function onMutedChanged() { root.showSink(); }
  }

  Connections {
    target: root.source?.ready ? root.source.audio : null

    function onMutedChanged() { root.showSource(); }
  }

  // brightnessctl -m: device,class,current,percent,max. The kernel only notifies inotify on actual_brightness, but that has
  // amdgpu's own curve applied (40% set reads as 34%), so its changes trigger reading brightness.
  Process {
    running: true
    command: ["brightnessctl", "-m", "-c", "backlight"]
    stdout: StdioCollector {
      onStreamFinished: {
        const fields = text.trim().split(",");
        if (fields.length < 5)
          return;
        brightness.max = Number(fields[4]);
        brightness.path = `/sys/class/backlight/${fields[0]}/brightness`;
        brightnessChange.path = `/sys/class/backlight/${fields[0]}/actual_brightness`;
      }
    }
  }

  FileView {
    id: brightness
    property real max
    property bool loadedOnce
    onLoaded: {
      if (loadedOnce)
        root.show("󰃠", Number(text()) / max, false);
      loadedOnce = true;
    }
  }

  FileView {
    id: brightnessChange
    watchChanges: true
    onFileChanged: brightness.reload()
  }

  Timer {
    id: hide
    interval: 1500
    onTriggered: window.visible = false
  }

  PanelWindow {
    id: window
    visible: false
    screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null
    anchors.bottom: true
    margins.bottom: 80
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "workstation-osd"
    mask: Region {}
    implicitWidth: 280
    implicitHeight: 40
    color: "transparent"

    Panel {
      anchors.fill: parent
      radius: height / 2

      Label {
        id: icon
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        text: root.icon
        color: root.muted ? Theme.muted : Theme.text
        font.pixelSize: 18
      }

      Rectangle {
        anchors.left: icon.right
        anchors.right: percent.left
        anchors.margins: 10
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: 3
        color: Theme.border

        Rectangle {
          width: parent.width * Math.min(root.value, 1)
          height: parent.height
          radius: parent.radius
          color: root.muted ? Theme.muted : Theme.accent
        }
      }

      Label {
        id: percent
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100) + "%"
        color: root.muted ? Theme.muted : Theme.text
      }
    }
  }
}
