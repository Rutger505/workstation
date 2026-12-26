pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root
  readonly property string font: "JetBrainsMonoNL Nerd Font"
  property real textScale: 1
  readonly property int fontSize: Math.round(13 * textScale)
  readonly property int menuFontSize: Math.round(fontSize * 1.15)
  readonly property int barHeight: Math.round(26 * textScale)
  // Lower than the bar: filled circles look bigger than the outlined bubbles
  readonly property int barWorkspaceSize: Math.round(20 * textScale)
  readonly property int barIconSize: Math.round(14 * textScale)
  readonly property int barSpacing: 4
  // Space beside the bar, same as gaps_out in hypr/looknfeel.lua; less above it to keep the bar low
  readonly property int barMargin: 8
  readonly property int barTopMargin: 4
  // Same outline as windows (hypr/looknfeel.lua): Hyprland draws border_size outside its rounding, so outer radius = 8 + 2
  readonly property int radius: 10
  readonly property int borderWidth: 2
  readonly property int innerRadius: 4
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

  Process {
    running: true
    command: ["sh", "-c", "gsettings get org.gnome.desktop.interface text-scaling-factor; exec gsettings monitor org.gnome.desktop.interface text-scaling-factor"]
    stdout: SplitParser {
      onRead: line => root.textScale = parseFloat(line.split(" ").pop()) || 1
    }
  }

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
