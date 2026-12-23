import QtQuick
import Quickshell
import Quickshell.Io

// Runs a bin/workstation-* status script printing {"text", "tooltip", "class"} (class: string or list), or nothing to hide.
// stream: the script keeps running and prints one such line per change; restarted when it exits,
// unless it printed nothing (hidden for good).
Scope {
  id: root
  required property list<string> command
  property int interval
  property bool stream

  property var output: ({})
  property bool printed
  readonly property string text: output.text ?? ""
  readonly property string tooltip: output.tooltip ?? ""
  readonly property list<string> classes: [].concat(output["class"] ?? [])

  function refresh() {
    process.running = true;
  }

  Process {
    id: process
    command: root.command
    running: true
    stdout: root.stream ? lines : collector
    onStarted: root.printed = false
    onExited: {
      if (root.stream && root.printed) {
        root.output = {};
        restart.start();
      }
    }
  }

  StdioCollector {
    id: collector
    onStreamFinished: root.output = text.trim() === "" ? {} : JSON.parse(text)
  }

  SplitParser {
    id: lines
    onRead: line => {
      root.printed = true;
      root.output = JSON.parse(line);
    }
  }

  Timer {
    id: restart
    interval: 5000
    onTriggered: root.refresh()
  }

  Timer {
    interval: root.interval * 1000
    running: root.interval > 0
    repeat: true
    onTriggered: root.refresh()
  }
}
