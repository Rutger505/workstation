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
  property var layout: ({ labels: [], others: [], top: 0, left: 0, right: 0 })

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

    const labels = place(items);
    const rows = labels.reduce((max, l) => Math.max(max, l.row + 1), 0);
    for (const label of labels) {
      label.y = -6 - (label.row + 1) * tier;
      label.toY = label.straight ? label.y + tier - 2 : label.y + tier / 2;
    }

    root.bound = bound;
    layout = {
      labels,
      others,
      top: -6 - rows * tier - (others.length > 0 ? tier : 0),
      left: Math.min(0, ...labels.map(l => l.left)),
      right: Math.max(keyboardWidth, ...labels.map(l => l.left + l.width))
    };
  }

  // Labels in rows above the keyboard. A line goes straight up from its key into the bottom of a label over it, or up to
  // the label's row and then sideways into its side: one bend at most. Labels may cover lines of other rows, so rows are
  // independent: the fewest rows where every label fits, labels dealt to rows in key order, each to the row it fits best.
  function place(items: var): var {
    for (let count = 1; ; count++) {
      const ends = Array(count).fill(-Infinity);
      const rows = items.map(item => {
        let best = 0;
        for (let row = 1; row < count; row++) {
          if (ends[row] < ends[best])
            best = row;
        }
        const spot = spots(item, ends[best])[0];
        ends[best] = spot ? spot.to : Infinity;
        return best;
      });
      const labels = [];
      for (let row = 0; row < count; row++) {
        const indices = items.map((_, i) => i).filter(i => rows[i] === row);
        const path = packRow(indices.map(i => items[i]));
        if (path === null)
          break;
        path.forEach((spot, t) => labels.push(Object.assign({}, items[indices[t]], {
          row,
          left: spot.x,
          attach: spot.straight ? spot.key : spot.x > spot.key ? spot.x : spot.x + items[indices[t]].width,
          straight: spot.straight
        })));
      }
      if (labels.length === items.length)
        return labels;
    }
  }

  // Where a label can go when its row is taken up to `after`: over its key (centred, or as far left as it still covers
  // the key) or beside it. `to` is where its label or sideways line ends.
  function spots(item: var, after: real): var {
    const min = -0.25 * keyboardWidth;
    const max = 1.25 * keyboardWidth;
    const key = item.key;
    const w = item.width;
    const from = Math.max(after + 6, min);
    return [Math.max(key - w / 2, from), Math.max(key - w + 6, from), key - reach - w, key + reach]
      .map(x => ({ x, key, straight: x + 6 <= key && x + w - 6 >= key, to: Math.max(x + w, key) }))
      .filter(spot => Math.min(spot.x, key) >= from && spot.x + w <= max && (spot.straight || spot.x + w + reach <= key || spot.x >= key + reach))
      .map(spot => Object.assign(spot, { cost: Math.abs(spot.x + w / 2 - key) + (spot.straight ? 0 : 20) }))
      .sort((a, b) => a.cost - b.cost);
  }

  // One row, its labels in key order: the cheapest spots where no label or sideways line overlaps another, or null.
  // Keeps per reachable end only the cheapest way there.
  function packRow(row: var): var {
    let states = [{ to: -Infinity, cost: 0, path: null }];
    for (const item of row) {
      const next = [];
      for (const state of states) {
        for (const spot of spots(item, state.to))
          next.push({ to: spot.to, cost: state.cost + spot.cost, path: { spot, before: state.path } });
      }
      if (next.length === 0)
        return null;
      next.sort((a, b) => a.to - b.to || a.cost - b.cost);
      states = [];
      for (const state of next) {
        if (states.length === 0 || state.cost < states[states.length - 1].cost)
          states.push(state);
      }
    }
    const path = [];
    for (let link = states.reduce((a, b) => b.cost < a.cost ? b : a).path; link; link = link.before)
      path.unshift(link.spot);
    return path;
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

      // Tinted backdrop, blurred by Hyprland's layer rule for this namespace (hypr/rules.lua)
      Rectangle {
        x: root.layout.left - 20
        y: root.layout.top - 20
        width: root.layout.right - root.layout.left + 40
        height: root.keyboardHeight - root.layout.top + 40
        radius: Theme.radius
        color: Qt.alpha(Theme.background, 0.6)
      }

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
            color: Theme.muted
          }

          Rectangle {
            visible: !line.modelData.straight
            x: Math.min(line.modelData.key, line.modelData.attach)
            y: line.modelData.toY
            width: Math.abs(line.modelData.attach - line.modelData.key) + 1
            height: 1
            color: Theme.muted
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
          radius: Theme.innerRadius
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
          radius: Theme.innerRadius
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
