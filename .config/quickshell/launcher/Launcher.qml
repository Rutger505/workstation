import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common

Scope {
  id: root
  readonly property var apps: DesktopEntries.applications.values
    .filter(entry => !entry.noDisplay)
    .map(entry => ({
      entry,
      name: entry.name.toLowerCase(),
      other: [entry.genericName, entry.command[0]?.split("/").pop() ?? "", ...entry.keywords].map(field => field.toLowerCase())
    }))
    .sort((a, b) => a.name.localeCompare(b.name))
  readonly property var words: input.text.toLowerCase().split(" ").filter(word => word !== "")
  readonly property var shown: words.length === 0 ? apps : apps
    .map(app => ({ app, score: words.reduce((score, word) => score * Math.max(2 * fuzzy(app.name, word), ...app.other.map(field => fuzzy(field, word))), 1) }))
    .filter(match => match.score > 0)
    .sort((a, b) => b.score - a.score || a.app.name.localeCompare(b.app.name))
    .map(match => match.app)

  // Ranking: prefix > word start > substring > scattered letters (fewer gaps first)
  function fuzzy(text: string, word: string): real {
    const at = text.indexOf(word);
    if (at >= 0)
      return at === 0 ? 4 : /[^a-z0-9]/.test(text[at - 1]) ? 3 : 2;
    let found = 0, gaps = 0, last = -1;
    for (let i = 0; i < text.length && found < word.length; i++) {
      if (text[i] !== word[found])
        continue;
      if (found > 0 && i > last + 1)
        gaps++;
      last = i;
      found++;
    }
    return found === word.length ? 1 / (1 + gaps) : 0;
  }

  readonly property int rowHeight: metrics.height + 24

  function launch(entry: var): void {
    window.visible = false;
    Quickshell.execDetached({
      command: ["uwsm", "app", "--", ...(entry.runInTerminal ? ["ghostty", "-e"] : []), ...entry.command],
      workingDirectory: entry.workingDirectory
    });
  }

  // qs ipc call launcher toggle
  IpcHandler {
    target: "launcher"

    function toggle(): void {
      if (window.visible) {
        window.visible = false;
        return;
      }
      input.text = "";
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
    WlrLayershell.namespace: "workstation-launcher"
    color: "transparent"
    onVisibleChanged: if (visible) input.forceActiveFocus()

    MouseArea {
      anchors.fill: parent
      onClicked: window.visible = false
    }

    Panel {
      anchors.centerIn: parent
      width: Math.min(40 * metrics.averageCharacterWidth + 40, window.width * 0.6)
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
            text: "> "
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
              else if (event.key === Qt.Key_Escape)
                window.visible = false;
              else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.shown.length > 0)
                  root.launch(root.shown[list.currentIndex].entry);
              } else
                return;
              event.accepted = true;
            }
          }
        }

        ListView {
          id: list
          width: parent.width
          height: Math.min(12, Math.floor(window.height * 0.75 / root.rowHeight)) * root.rowHeight
          clip: true
          model: root.shown
          boundsBehavior: Flickable.StopAtBounds
          onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

          delegate: Rectangle {
            id: row
            required property var modelData
            readonly property bool selected: ListView.isCurrentItem
            readonly property string icon: modelData.entry.icon
            width: ListView.view.width
            height: root.rowHeight
            radius: Theme.innerRadius
            color: selected ? Theme.accent : "transparent"

            IconImage {
              id: iconImage
              x: 8
              anchors.verticalCenter: parent.verticalCenter
              implicitSize: metrics.height + 14
              // Webapp entries (workstation-webapp-install) point Icon= at a file
              source: row.icon.startsWith("/") ? "file://" + row.icon : Quickshell.iconPath(row.icon, "application-x-executable")
            }

            MenuLabel {
              x: iconImage.x + iconImage.width + 12
              width: parent.width - x - 8
              anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.entry.name
              color: row.selected ? Theme.background : Theme.text
              elide: Text.ElideRight
            }

            MouseArea {
              anchors.fill: parent
              onClicked: root.launch(row.modelData.entry)
            }
          }
        }
      }
    }
  }
}
