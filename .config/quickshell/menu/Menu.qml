import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// dmenu for scripts, opened by bin/workstation-menu
Scope {
  id: root
  property string result
  property string prompt
  property bool info
  property int withNth: 1
  property var items: []
  readonly property var words: input.text.toLowerCase().split(" ").filter(word => word !== "")
  readonly property var shown: items.filter(item => words.every(word => item.search.includes(word)))
  readonly property int rowHeight: metrics.height + 12
  readonly property int imageHeight: 80
  readonly property int listHeight: items.reduce((sum, item) => sum + (item.imageId ? imageHeight : rowHeight), 0)
  readonly property int longest: items.reduce((max, item) => Math.max(max, item.display.length), 0)

  // The script blocks reading its FIFO: a line selects, closing it empty cancels. A second menu cancels the first.
  function finish(line: var): void {
    if (result === "")
      return;
    Quickshell.execDetached(["timeout", "2", "sh", "-c", '[ -p "$2" ] && printf %s "$1" >"$2"', "sh", line === null ? "" : line + "\n", result]);
    result = "";
    window.visible = false;
  }

  function escaped(text: string): string {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;").replace(/\t/g, "&nbsp;&nbsp;&nbsp;&nbsp;");
  }

  function highlight(text: string, selected: bool): string {
    const lower = text.toLowerCase();
    const marked = [];
    for (const word of words) {
      const at = lower.indexOf(word);
      for (let i = at; at >= 0 && i < at + word.length; i++)
        marked[i] = true;
    }
    let html = "";
    let start = 0;
    for (let i = 1; i <= text.length; i++) {
      if (i < text.length && !!marked[i] === !!marked[start])
        continue;
      const part = escaped(text.slice(start, i));
      html += marked[start] ? `<font color="${selected ? Theme.background : Theme.accent}">${part}</font>` : part;
      start = i;
    }
    return html;
  }

  Component.onDestruction: finish(null)

  // qs ipc call menu open ITEMS_FILE RESULT_FIFO PROMPT INFO WITH_NTH
  IpcHandler {
    target: "menu"

    function open(items: string, result: string, prompt: string, info: bool, withNth: int): void {
      root.finish(null);
      root.prompt = prompt;
      root.info = info;
      root.withNth = withNth;
      root.result = result;
      file.path = items;
    }
  }

  FileView {
    id: file
    onLoaded: {
      if (root.result === "")
        return;
      root.items = text().split("\n").filter(line => line !== "").map(line => {
        const image = line.match(/^(\d+)\t\[\[ binary data (.*) (\S+ \d+x\d+) \]\]$/); // from cliphist
        const imageId = image?.[1] ?? "";
        const display = image ? `${image[3]}, ${image[2]}` : line.split("\t").slice(root.withNth - 1).join("\t");
        return { line, display, imageId, search: display.toLowerCase() };
      });
      input.text = "";
      window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
      window.visible = true;
    }
    onLoadFailed: root.finish(null)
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
    WlrLayershell.namespace: "workstation-menu"
    color: "transparent"
    onVisibleChanged: if (visible) input.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: root.finish(null)
    }

    Panel {
      anchors.centerIn: parent
      width: Math.min(Math.max(22, root.info ? root.longest : Math.min(root.longest, 56)) * metrics.averageCharacterWidth + 40, window.width * 0.6)
      height: content.implicitHeight + 20

      MouseArea {
        anchors.fill: parent
      }

      Column {
        id: content
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 6

        Row {
          x: 8
          width: parent.width - 16

          MenuLabel {
            id: promptLabel
            text: root.prompt
            color: Theme.muted
          }

          TextInput {
            id: input
            width: parent.width - promptLabel.width
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.menuFontSize
            clip: true
            onTextChanged: list.currentIndex = 0
            Keys.onPressed: event => {
              const ctrl = event.modifiers & Qt.ControlModifier;
              if (event.key === Qt.Key_Down || ctrl && event.key === Qt.Key_J)
                list.incrementCurrentIndex();
              else if (event.key === Qt.Key_Up || ctrl && event.key === Qt.Key_K)
                list.decrementCurrentIndex();
              else if (event.key === Qt.Key_Escape || root.info && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter))
                root.finish(null);
              else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.shown.length > 0)
                  root.finish(root.shown[list.currentIndex].line);
              } else
                return;
              event.accepted = true;
            }
          }
        }

        ListView {
          id: list
          width: parent.width
          height: Math.min(root.listHeight, (root.info ? 20 : 15) * root.rowHeight, window.height * 0.8)
          clip: true
          model: root.shown
          boundsBehavior: Flickable.StopAtBounds
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: !root.info && ListView.isCurrentItem
            width: ListView.view.width
            height: modelData.imageId ? root.imageHeight : root.rowHeight
            radius: Theme.innerRadius
            color: selected ? Theme.accent : "transparent"

            Process {
              readonly property string path: root.result.replace(/[^/]*$/, "image-" + row.modelData.imageId)
              running: row.modelData.imageId !== ""
              command: ["sh", "-c", 'cliphist decode "$1" >"$2"', "sh", row.modelData.imageId, path]
              onExited: code => {
                if (code === 0)
                  thumbnail.source = "file://" + path;
              }
            }

            Image {
              id: thumbnail
              x: 8
              visible: row.modelData.imageId !== ""
              width: visible ? 120 : 0
              height: parent.height - 8
              anchors.verticalCenter: parent.verticalCenter
              sourceSize: Qt.size(240, 144)
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }

            MenuLabel {
              x: thumbnail.visible ? thumbnail.x + thumbnail.width + 8 : 8
              width: parent.width - x - 8
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.StyledText
              text: root.highlight(row.modelData.display, row.selected)
              color: row.selected ? Theme.background : Theme.text
              elide: Text.ElideRight
            }

            MouseArea {
              anchors.fill: parent
              enabled: !root.info
              onClicked: root.finish(row.modelData.line)
            }
          }
        }
      }
    }
  }
}
