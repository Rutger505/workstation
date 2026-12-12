pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  readonly property string font: "JetBrainsMonoNL Nerd Font"
  readonly property int fontSize: 13
  readonly property color background: palette.background
  readonly property color surface: palette.surface
  readonly property color border: palette.border
  readonly property color text: palette.text
  readonly property color muted: palette.muted
  readonly property color accent: palette.accent
  readonly property color red: palette.red
  readonly property color green: palette.green
  readonly property color yellow: palette.yellow
  readonly property color blue: palette.blue
  readonly property color magenta: palette.magenta
  readonly property color cyan: palette.cyan

  FileView {
    path: Quickshell.env("HOME") + "/.config/workstation/theme/quickshell.json"
    watchChanges: true
    onFileChanged: reload()

    JsonAdapter {
      id: palette
      property string background
      property string surface
      property string border
      property string text
      property string muted
      property string accent
      property string red
      property string green
      property string yellow
      property string blue
      property string magenta
      property string cyan
    }
  }
}
