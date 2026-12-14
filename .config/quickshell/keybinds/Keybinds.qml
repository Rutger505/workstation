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
  readonly property int reach: 8
  readonly property int fontSize: Theme.fontSize - 2
  property bool active
  property int modmask
  property var bound: ({})
  property var layout: ({ labels: [], others: [], top: 0 })
  property var placed: ({})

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
      return { text, width: metrics.advanceWidth(text) + 12, key: key.x + key.w / 2, fromY: key.y + key.h / 2 };
    }).filter(item => item !== null).sort((a, b) => a.key - b.key);

    const id = JSON.stringify(items);
    const labels = placed[id] ?? (placed[id] = place(items));
    const rows = labels.reduce((max, l) => Math.max(max, l.row + 1), 0);
    for (const label of labels) {
      label.y = -6 - (label.row + 1) * tier;
      label.toY = label.straight ? label.y + tier - 2 : label.y + tier / 2;
    }

    root.bound = bound;
    layout = {
      labels,
      others,
      top: -6 - rows * tier - (others.length > 0 ? tier : 0)
    };
  }

  // Labels in rows above the keyboard. A line goes straight up from its key into the bottom of a label over it, or up to
  // the label's row and then sideways into its side: one bend at most. Sideways parts may cross lines of higher labels,
  // but no line runs through a label. Stacks row by row from the top, then tries fewer rows; cached, it takes a moment.
  function place(items: var): var {
    const cache = {};
    const start = stack(items);
    let best = climb(items, start.rows, start.count, cache);
    // One row less: merge each pair of neighbouring rows in turn, then let the climb spread them out again
    for (let count = start.count - 1; count >= 1; count--) {
      let found = null;
      for (let merged = 0; merged < count && !found; merged++) {
        const tried = climb(items, best.rows.map(r => r > merged ? r - 1 : r), count, cache);
        if (tried.missing === 0)
          found = tried;
      }
      if (!found)
        break;
      best = found;
    }
    return best.labels;
  }

  // Top row first with every label that fits, each next row below with what's left between the lines coming down
  function stack(items: var): var {
    const rows = [];
    let left = items.map((_, i) => i);
    for (let r = 0; left.length > 0; r--) {
      const fits = packRow(items, left, items.filter((_, i) => rows[i] !== undefined).map(item => item.key));
      left.forEach((i, t) => {
        if (fits.path[t])
          rows[i] = r;
      });
      left = left.filter(i => rows[i] === undefined);
    }
    const count = 1 - Math.min(...rows);
    return { rows: rows.map(r => r + count - 1), count };
  }

  // Moves single labels to other rows while that places more of them or brings them closer to their keys
  function climb(items: var, rows: var, count: int, cache: var): var {
    let current = arrange(items, rows, cache);
    for (let improved = true; improved;) {
      improved = false;
      items.forEach((_, i) => {
        for (let row = 0; row < count; row++) {
          if (row === rows[i])
            continue;
          const was = rows[i];
          rows[i] = row;
          const tried = arrange(items, rows, cache);
          if (tried.cost < current.cost) {
            current = tried;
            improved = true;
          } else {
            rows[i] = was;
          }
        }
      });
    }
    current.rows = rows.slice();
    return current;
  }

  // A row's packing only depends on its labels and the ones above it: cached across tries
  function arrange(items: var, rows: var, cache: var): var {
    const labels = [];
    let cost = 0;
    let missing = 0;
    for (let row = Math.max(...rows); row >= 0; row--) {
      const indices = items.map((_, i) => i).filter(i => rows[i] === row);
      const above = items.map((_, i) => i).filter(i => rows[i] > row);
      const id = indices.join() + "|" + above.join();
      const packed = cache[id] ?? (cache[id] = packRow(items, indices, above.map(i => items[i].key)));
      cost += packed.cost;
      packed.path.forEach((spot, t) => {
        if (!spot) {
          missing++;
          return;
        }
        const item = items[indices[t]];
        labels.push(Object.assign({}, item, {
          row,
          left: spot.x,
          attach: spot.straight ? item.key : spot.x > item.key ? spot.x : spot.x + item.width,
          straight: spot.straight
        }));
      });
    }
    return { labels, missing, cost };
  }

  // One row, its items in key order: each label covers its key or sits beside it, clear of the lines from above (keys);
  // key-to-label stretches don't overlap. Dynamic programming over candidate spots, a skipped label costs a lot, wider ones more.
  function packRow(items: var, indices: var, keys: var): var {
    const min = -0.5 * keyboardWidth;
    const max = 1.5 * keyboardWidth;
    let states = [{ to: -Infinity, cost: 0, path: null }];
    for (const i of indices) {
      const key = items[i].key;
      const w = items[i].width;
      const spots = [key - w / 2, key - reach - w, key + reach, min, max - w, ...keys.map(k => k + 4), ...keys.map(k => k - 4 - w)]
        .filter(x => x >= min && x + w <= max && !keys.some(k => k > x - 4 && k < x + w + 4))
        .map(x => ({ x, straight: x + 6 <= key && x + w - 6 >= key }))
        .filter(spot => spot.straight || spot.x <= key - reach - w || spot.x >= key + reach);
      const next = states.map(state => ({ to: state.to, cost: state.cost + 1e6 + w * 1e4, path: { spot: null, before: state.path } }));
      for (const spot of spots) {
        const from = Math.min(spot.x, key);
        let before = null;
        for (const state of states) {
          if (from >= state.to + 6 && (!before || state.cost < before.cost))
            before = state;
        }
        if (before)
          next.push({ to: Math.max(spot.x + w, key), cost: before.cost + Math.abs(spot.x + w / 2 - key) + (spot.straight ? 0 : 20), path: { spot, before: before.path } });
      }
      // Only states that end further right for less cost are worth keeping
      next.sort((a, b) => a.to - b.to || a.cost - b.cost);
      states = [];
      for (const state of next) {
        if (states.length === 0 || state.cost < states[states.length - 1].cost)
          states.push(state);
      }
    }
    const best = states.reduce((a, b) => b.cost < a.cost ? b : a);
    const path = [];
    for (let link = best.path; link; link = link.before)
      path.unshift(link.spot);
    return { cost: best.cost, path };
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
