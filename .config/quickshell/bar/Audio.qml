import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.common

Module {
  id: root
  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property bool muted: sink?.audio?.muted ?? false
  readonly property real volume: sink?.audio?.volume ?? 0
  readonly property PwObjectTracker tracker: PwObjectTracker {
    objects: [root.sink]
  }

  icon: !sink?.audio ? "" : muted ? "󰝟" : volume < 0.34 ? "󰕿" : volume < 0.67 ? "󰖀" : "󰕾"
  text: Math.round(volume * 100) + "%"
  percent: muted ? 0 : volume * 100
  color: muted ? Theme.muted : Theme.blue
  textColor: muted ? Theme.muted : Theme.text
  tooltip: sink?.description ?? ""
  onClicked: mouse => {
    if (mouse.button === Qt.LeftButton)
      Quickshell.execDetached(["qs", "ipc", "call", "audio", "toggle"]);
    else
      sink.audio.muted = !muted;
  }
  onWheel: wheel => sink.audio.volume = Math.max(0, Math.min(1, volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)))
}
