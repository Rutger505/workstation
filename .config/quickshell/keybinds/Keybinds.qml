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
  readonly property int fontSize: Theme.fontSize - 2
  property bool active
  property int modmask
  property var bound: ({})
  property var layout: ({ labels: [], others: [], top: 0, overflow: 0 })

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
      return { text, width: metrics.advanceWidth(text) + 12, center: key.x + key.w / 2, fromY: key.y + key.h / 2 };
    }).filter(item => item !== null).sort((a, b) => a.center - b.center);

    const one = place(items, 1);
    const labels = one.width <= keyboardWidth * 1.5 ? one.labels : place(items, 2).labels;
    const tiers = labels.reduce((max, label) => Math.max(max, label.row + 1), 0);
    const channel = route(labels);
    for (const label of labels) {
      label.y = -channel - (label.row + 1) * tier;
      label.toY = label.y + tier / 2;
    }

    root.bound = bound;
    layout = {
      labels,
      others,
      top: -channel - tiers * tier - (others.length > 0 ? tier : 0),
      overflow: labels.reduce((max, label) => Math.max(max, -label.lo, label.hi - keyboardWidth), 0)
    };
  }

  // Labels in rows above the keyboard, each beside the end of its line and in the same order as their keys.
  // A line passes lower rows only between labels, so rows interlock like bricks.
  function place(items: var, rows: int): var {
    const placed = [];
    for (const item of items) {
      let best = null;
      for (let row = 0; row < rows; row++) {
        for (const side of [1, -1]) {
          let p = placed.length > 0 ? placed[placed.length - 1].p + 8 : 0;
          for (let moved = true; moved;) {
            moved = false;
            const lo = side > 0 ? p : p - item.width;
            const hi = lo + item.width;
            for (const o of placed) {
              let next = null;
              if (o.row === row && lo < o.hi + 7.99 && o.lo < hi + 7.99)
                next = o.hi + 8;
              else if (o.row > row && o.p >= lo - 3 && o.p <= hi + 3)
                next = o.p + 4;
              else if (o.row < row && p >= o.lo - 3 && p <= o.hi + 3)
                next = o.hi + 4 - (side > 0 ? 0 : item.width);
              if (next !== null) {
                p = next + (side > 0 ? 0 : item.width);
                moved = true;
                break;
              }
            }
          }
          if (best === null || p < best.p - 0.5 || (Math.abs(p - best.p) <= 0.5 && row < best.row)) {
            const lo = side > 0 ? p : p - item.width;
            best = Object.assign({}, item, { row, p, lo, hi: lo + item.width });
          }
        }
      }
      placed.push(best);
    }
    if (placed.length === 0)
      return { labels: [], width: 0 };

    // Shift the block as close to the keys as it gets, centred on the keyboard when wider
    const lo = Math.min(...placed.map(l => l.lo));
    const hi = Math.max(...placed.map(l => l.hi));
    const half = Math.max(keyboardWidth, hi - lo) / 2;
    const offsets = placed.map(l => l.center - l.p).sort((a, b) => a - b);
    const shift = Math.min(Math.max(offsets[Math.floor(offsets.length / 2)], keyboardWidth / 2 - half - lo), keyboardWidth / 2 + half - hi);
    for (const l of placed) {
      l.p += shift;
      l.lo += shift;
      l.hi += shift;
    }
    return { labels: placed, width: hi - lo };
  }

  // Lines go up from the key to a track, across to the label's x, up to the label. Tracks are stacked
  // so lines never cross: of two lines going the same way, the one starting further out turns higher.
  // Returns the height between the keyboard and the labels.
  function route(labels: var): real {
    const right = labels.filter(l => l.p > l.center + 0.5);
    const left = labels.filter(l => l.p < l.center - 0.5);
    for (const l of labels)
      l.track = -1;
    for (let i = right.length - 1; i >= 0; i--)
      right[i].track = 1 + right.slice(i + 1).filter(o => o.center < right[i].p + 4).reduce((max, o) => Math.max(max, o.track), -1);
    for (let i = 0; i < left.length; i++)
      left[i].track = 1 + left.slice(0, i).filter(o => o.center > left[i].p - 4).reduce((max, o) => Math.max(max, o.track), -1);
    const tracks = labels.reduce((max, l) => Math.max(max, l.track + 1), 0);
    for (const l of labels)
      l.trackY = -6 - l.track * 5;
    return labels.length === 0 ? 0 : 6 + tracks * 5 + 4;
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

      Rectangle {
        x: -root.padding - root.layout.overflow
        y: root.layout.top - root.padding
        width: parent.width - 2 * x
        height: parent.height - y + root.padding
        radius: 12
        color: Qt.alpha(Theme.background, 0.6)

        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
      }

      Repeater {
        model: root.layout.labels

        Item {
          id: line
          required property var modelData
          readonly property real from: Math.min(modelData.center, modelData.p)

          NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

          Rectangle {
            x: line.modelData.center
            y: line.modelData.trackY
            width: 1
            height: line.modelData.fromY - y
            color: Theme.accent
          }

          Rectangle {
            x: line.from
            y: line.modelData.trackY
            width: Math.abs(line.modelData.p - line.modelData.center) + 1
            height: 1
            color: Theme.accent
          }

          Rectangle {
            x: line.modelData.p
            y: line.modelData.toY
            width: 1
            height: line.modelData.trackY - y + 1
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
          x: modelData.lo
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
