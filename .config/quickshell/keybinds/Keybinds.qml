import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// Keyboard with the binds of the held modifiers, shown by hypr/keybinds.lua
Scope {
  id: root
  readonly property int unit: 40
  readonly property int gap: 3
  readonly property int tier: 20
  readonly property int padding: 18
  readonly property int channel: 5
  readonly property int fontSize: Theme.fontSize - 2
  property bool active
  property int modmask
  property var bound: ({})
  property var layout: ({ labels: [], others: [], top: 0 })

  // US ANSI laptop without numpad: [keysym, label, width]; "mod:<modmask bit>" for modifiers (only the left one fills when held),
  // an array for stacked half-height keys, an empty label without keysym for a gap
  readonly property real fkey: 14 / 15
  readonly property var rows: [
    [["Escape", "Esc", fkey], ...[0, 4, 8].map(start => [["", "", 0.25],
      ...Array.from({ length: 4 }, (_, i) => [`F${start + i + 1}`, `F${start + i + 1}`, fkey])]).reduce((a, b) => a.concat(b)), ["", "", 0.25],
      ["Print", "PrtSc", fkey], ["Delete", "Del", fkey]],
    [["grave", "`"], ..."1234567890".split("").map(c => [c, c]), ["minus", "-"], ["equal", "="], ["BackSpace", "⌫", 2]],
    [["Tab", "Tab", 1.5], ..."QWERTYUIOP".split("").map(c => [c, c]), ["bracketleft", "["], ["bracketright", "]"], ["backslash", "\\", 1.5]],
    [["Caps_Lock", "Caps", 1.75], ..."ASDFGHJKL".split("").map(c => [c, c]), ["semicolon", ";"], ["apostrophe", "'"], ["Return", "Enter", 2.25]],
    [["mod:1", "Shift", 2.25], ..."ZXCVBNM".split("").map(c => [c, c]), ["comma", ","], ["period", "."], ["slash", "/"], ["mod:1", "Shift", 2.75]],
    [["mod:4", "Ctrl", 1.25], ["", "Fn"], ["mod:64", "Super", 1.25], ["mod:8", "Alt", 1.25], ["space", "", 5.25], ["mod:8", "Alt"], ["mod:4", "Ctrl"],
      ["Left", "←"], [["Up", "↑"], ["Down", "↓"]], ["Right", "→"]]
  ]
  readonly property var rowHeights: [0.6, 1, 1, 1, 1, 1]
  readonly property var mouseNames: ({ "mouse:272": "LMB", "mouse:273": "RMB", "mouse:274": "MMB", "mouse_down": "Scroll down", "mouse_up": "Scroll up" })

  readonly property var keys: {
    const keys = [];
    const seenMods = new Set();
    let y = 0;
    rows.forEach((row, r) => {
      const height = rowHeights[r] * unit;
      let x = 0;
      for (const [id, label, width = 1] of row) {
        const w = width * unit - gap;
        const parts = Array.isArray(id) ? [id, label] : [[id, label]];
        parts.forEach(([part, text], i) => {
          if (part === "" && text === "")
            return;
          const h = (height - gap * (parts.length - 1)) / parts.length - (parts.length === 1 ? gap : 0);
          const key = { id: part.toUpperCase(), x, y: y + i * (h + gap), w, h, text, mod: 0 };
          if (part.startsWith("mod:")) {
            key.id = "";
            key.mod = seenMods.has(part) ? 0 : Number(part.slice(4));
            seenMods.add(part);
          }
          keys.push(key);
        });
        x += width * unit;
      }
      y += height;
    });
    return keys;
  }
  readonly property real keyboardWidth: 15 * unit - gap
  readonly property real keyboardHeight: rowHeights.reduce((sum, h) => sum + h * unit, 0) - gap
  readonly property real labelsWidth: keyboardWidth * 1.6

  function build(binds: var): void {
    const bound = {};
    for (const bind of binds) {
      if (bind.modmask === modmask && bind.submap === "" && bind.key !== "" && !(bind.key.toUpperCase() in bound))
        bound[bind.key.toUpperCase()] = bind.description;
    }

    // Workspace binds on 1-9: one label on 1, "#" for the number
    const labelled = Object.assign({}, bound);
    const workspace = labelled["1"];
    if (workspace?.includes("1") && [..."23456789"].every(d => labelled[d] === workspace.replace("1", d))) {
      labelled["1"] = workspace.replace("1", "#");
      for (const d of "23456789")
        delete labelled[d];
    }

    const onKeyboard = new Set(keys.map(key => key.id));
    const others = Object.entries(bound).filter(([key]) => !onKeyboard.has(key)).map(([key, description]) =>
      `${mouseNames[key.toLowerCase()] ?? key}  ${description}`);

    // Keys sharing a description (HJKL and the arrows) get one label, on the first
    const seen = new Set();
    const items = keys.filter(key => key.id in labelled).map(key => {
      const text = labelled[key.id];
      delete labelled[key.id];
      if (seen.has(text))
        return null;
      seen.add(text);
      return { text, width: metrics.advanceWidth(text) + 12, key: key.x + key.w / 2, fromY: key.y + key.h / 2 };
    }).filter(item => item !== null).sort((a, b) => a.key - b.key);

    // More than two rows barely narrows it: every line into a higher row needs a gap in all rows below
    const single = place(items, 1);
    const rows = items.length === 0 ? 0 : Math.max(...single.map(l => l.left + l.width)) - Math.min(...single.map(l => l.left)) <= labelsWidth ? 1 : 2;
    const labels = rows === 1 ? single : place(items, 2);
    const channels = route(labels);
    const base = -6 - Math.max(channels - 1, 0) * channel - 6;
    for (const label of labels) {
      label.y = base - (label.row + 1) * tier;
      label.toY = label.straight ? label.y + tier - 2 : -6 - label.channel * channel;
    }

    root.bound = bound;
    layout = {
      labels,
      others,
      top: base - rows * tier - (others.length > 0 ? tier : 0)
    };
  }

  // Labels in key order, dealt over `rows` rows bottom up and packed side by side, centred on the keyboard. A line
  // goes up from its key, jogs sideways just above the keyboard and goes up into its label (its attach point), passing
  // lower rows through the gaps between their labels. Keeping the attach points in key order means no lines cross.
  // Lines into higher rows attach near the label's left edge so lower rows stay narrow.
  function place(items: var, rows: int): var {
    const free = Array(rows).fill(0);
    let last = -8;
    const labels = items.map((item, i) => {
      const row = i % rows;
      const min = Math.max(last + 8, ...free.slice(0, row));
      const left = Math.max(free[row], min - item.width / 2);
      const attach = Math.max(min, left + (row === 0 ? item.width / 2 : 8));
      free[row] = left + item.width + 6;
      for (let lower = 0; lower < row; lower++)
        free[lower] = Math.max(free[lower], attach + 6);
      last = attach;
      return Object.assign({}, item, { row, left, attach });
    });
    const shift = keyboardWidth / 2 - (Math.min(...labels.map(l => l.left)) + Math.max(...labels.map(l => l.left + l.width))) / 2;
    for (const label of labels) {
      label.left += shift;
      label.attach += shift;
    }
    return labels;
  }

  // Each sideways jog gets a channel above the keyboard. Of two overlapping jogs to the same side, the one whose key lies
  // further that way stays lower, so a line never crosses another. Returns the number of channels.
  function route(labels: var): int {
    let channels = 0;
    for (const side of [-1, 1]) {
      const movers = labels.filter(l => Math.sign(Math.round(l.attach - l.key)) === side).sort((a, b) => side * (b.key - a.key));
      movers.forEach((label, i) => {
        label.channel = movers.slice(0, i).filter(o => side * (label.attach - o.key) >= -4).reduce((max, o) => Math.max(max, o.channel + 1), 0);
        channels = Math.max(channels, label.channel + 1);
      });
    }
    for (const label of labels)
      label.straight = label.channel === undefined;
    return channels;
  }

  // qs ipc call keybinds open MODMASK / close
  IpcHandler {
    target: "keybinds"

    function open(modmask: int): void {
      root.active = true;
      root.modmask = modmask;
      hyprctl.running = false;
      hyprctl.running = true;
    }

    function close(): void {
      root.active = false;
      hyprctl.running = false;
      window.visible = false;
    }
  }

  Process {
    id: hyprctl
    command: ["hyprctl", "-j", "binds"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!root.active)
          return;
        root.build(JSON.parse(text));
        if (!window.visible) {
          window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
          window.visible = true;
        }
      }
    }
  }

  FontMetrics {
    id: metrics
    font.family: Theme.font
    font.pixelSize: root.fontSize
  }

  // Covers the whole screen (click-through) so switching combos never resizes the surface, which made the keyboard jump
  PanelWindow {
    id: window
    visible: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "workstation-keybinds"
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}
    color: "transparent"

    Item {
      id: board
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 32 + root.padding
      width: root.keyboardWidth
      height: root.keyboardHeight

      Repeater {
        model: root.layout.labels

        Item {
          id: line
          required property var modelData

          NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

          Rectangle {
            x: line.modelData.key
            y: line.modelData.toY
            width: 1
            height: line.modelData.fromY - y
            color: Theme.accent
          }

          Rectangle {
            visible: !line.modelData.straight
            x: Math.min(line.modelData.key, line.modelData.attach)
            y: line.modelData.toY
            width: Math.abs(line.modelData.attach - line.modelData.key) + 1
            height: 1
            color: Theme.accent
          }

          Rectangle {
            visible: !line.modelData.straight
            x: line.modelData.attach
            y: line.modelData.y + root.tier - 2
            width: 1
            height: line.modelData.toY - y
            color: Theme.accent
          }
        }
      }

      Repeater {
        model: root.keys

        Rectangle {
          id: key
          required property var modelData
          readonly property bool filled: modelData.id in root.bound || (root.modmask & modelData.mod) !== 0
          x: modelData.x
          y: modelData.y
          width: modelData.w
          height: modelData.h
          radius: 4
          color: Qt.alpha(Theme.accent, filled ? 1 : 0)
          border.width: 1
          border.color: Theme.accent

          Behavior on color { ColorAnimation { duration: 120 } }

          Label {
            anchors.centerIn: parent
            text: key.modelData.text
            color: key.filled ? Theme.background : Theme.muted
            font.pixelSize: key.height < 24 ? root.fontSize - 3 : root.fontSize

            Behavior on color { ColorAnimation { duration: 120 } }
          }
        }
      }

      Repeater {
        model: root.layout.labels

        Rectangle {
          required property var modelData
          x: modelData.left
          y: modelData.y + 2
          width: modelData.width
          height: root.tier - 4
          radius: 4
          color: Theme.accent

          NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

          Label {
            anchors.centerIn: parent
            text: parent.modelData.text
            color: Theme.background
            font.pixelSize: root.fontSize
          }
        }
      }

      Label {
        visible: root.layout.others.length > 0
        y: root.layout.top
        width: parent.width
        height: root.tier
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        font.pixelSize: root.fontSize
        text: root.layout.others.join("     ")
        color: Theme.muted
      }
    }
  }
}
