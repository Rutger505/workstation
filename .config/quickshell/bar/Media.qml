import QtQuick
import Quickshell.Services.Mpris
import qs.common

Module {
  readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
  readonly property string track: player ? [player.trackTitle, player.trackArtist].filter(s => s).join(" - ") : ""

  visible: player !== null && player.playbackState !== MprisPlaybackState.Stopped && track !== ""
  text: track.length > 40 ? track.slice(0, 39) + "…" : track
  color: player?.isPlaying ? Theme.text : Theme.muted
  tooltip: player ? player.identity + ": " + track : ""
  onClicked: mouse => {
    if (mouse.button === Qt.LeftButton)
      player.togglePlaying();
    else if (mouse.button === Qt.MiddleButton)
      player.previous();
    else
      player.next();
  }
}
