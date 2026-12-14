import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

Module {
  readonly property string pattern: "discord|com\\.discord\\.libdiscord"
  readonly property bool running: ToplevelManager.toplevels.values.some(t => new RegExp("^(" + pattern + ")$").test(t.appId))

  visible: DesktopEntries.applications.values.some(e => e.id.toLowerCase().startsWith("discord"))
  text: "󰙯"
  color: running ? Theme.text : Theme.muted
  tooltip: "Discord"
  onClicked: Quickshell.execDetached(["workstation-launch-or-focus", pattern, "discord"])
}
