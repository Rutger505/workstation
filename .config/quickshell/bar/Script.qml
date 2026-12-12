import QtQuick
import Quickshell
import Quickshell.Io

// Runs a bin/workstation-* status script printing {"text", "tooltip", "class"}, or nothing to hide
Scope {
  id: root
  required property list<string> command
  property int interval

  property var output: ({})
  readonly property string text: output.text ?? ""
  readonly property string tooltip: output.tooltip ?? ""
  readonly property string cls: output["class"] ?? ""

  function refresh() {
    process.running = true;
  }

  Process {
    id: process
    command: root.command
    running: true
    stdout: StdioCollector {
      onStreamFinished: root.output = text.trim() === "" ? {} : JSON.parse(text)
    }
  }

  Timer {
    interval: root.interval * 1000
    running: root.interval > 0
    repeat: true
    onTriggered: root.refresh()
  }
}
