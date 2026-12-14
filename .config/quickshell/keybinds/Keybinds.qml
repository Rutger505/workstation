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
  property int modmask
  property var binds: []
  property var layout: ({ keys: [], labels: [], others: [], width: 0, height: 0, top: 0, overflow: 0 })

  // US ANSI laptop without numpad: [keysym, label, width]; "mod:<modmask bit>" for modifiers (never bound, only the left one fills when held), an array for stacked half-height keys
  readonly property var rows: [
    [["Escape", "Esc"], ...Array.from({ length: 12 }, (_, i) => [`F${i + 1}`, `F${i + 1}`]), ["Print", "PrtSc"], ["Delete", "Del"]],
    [["grave", "`"], ..."1234567890".split("").map(c => [c, c]), ["minus", "-"], ["equal", "="], ["BackSpace", "⌫", 2]],
    [["Tab", "Tab", 1.5], ..."QWERTYUIOP".split("").map(c => [c, c]), ["bracketleft", "["], ["bracketright", "]"], ["backslash", "\\", 1.5]],
    [["Caps_Lock", "Caps", 1.75], ..."ASDFGHJKL".split("").map(c => [c, c]), ["semicolon", ";"], ["apostrophe", "'"], ["Return", "Enter", 2.25]],
    [["mod:1", "Shift", 2.25], ..."ZXCVBNM".split("").map(c => [c, c]), ["comma", ","], ["period", "."], ["slash", "/"], ["mod:1", "Shift", 2.75]],
    [["mod:4", "Ctrl", 1.25], ["", "Fn"], ["mod:64", "Super", 1.25], ["mod:8", "Alt", 1.25], ["space", "", 5.25], ["mod:8", "Alt"], ["mod:4", "Ctrl"],
      ["Left", "←"], [["Up", "↑"], ["Down", "↓"]], ["Right", "→"]]
  ]
  readonly property var rowHeights: [0.6, 1, 1, 1, 1, 1]
  readonly property var mouseNames: ({ "mouse:272": "LMB", "mouse:273": "RMB", "mouse:274": "MMB", "mouse_down": "Scroll down", "mouse_up": "Scroll up" })

  function build(): void {
    const descriptions = {};
    for (const bind of binds) {
      if (bind.modmask === modmask && bind.submap === "" && bind.key !== "" && !(bind.key.toUpperCase() in descriptions))
        descriptions[bind.key.toUpperCase()] = bind.description;
    }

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
          const h = (height - gap * (parts.length - 1)) / parts.length - (parts.length === 1 ? gap : 0);
          const key = { x, y: y + i * (h + gap), w, h, text, description: null, held: false };
          if (part.startsWith("mod:")) {
            key.held = !seenMods.has(part) && (modmask & Number(part.slice(4))) !== 0;
            seenMods.add(part);
          } else if (part !== "")
            key.description = descriptions[part.toUpperCase()] ?? null;
          if (key.description !== null)
            delete descriptions[part.toUpperCase()];
          keys.push(key);
        });
        x += width * unit;
      }
      y += height;
    });
    const keyboardWidth = rows[0].reduce((sum, key) => sum + (key[2] ?? 1) * unit, 0) - gap;
    const keyboardHeight = y - gap;

    // Binds without a key on the drawing: mouse buttons, media keys, ...
    const others = Object.entries(descriptions).map(([key, description]) =>
      `${mouseNames[key.toLowerCase()] ?? key}  ${description}`);

    // Everything above the keyboard, so the window grows upwards and the keyboard never moves.
    // A vertical line from each key up to its tier, the label beside the line end. Filled tier by tier from the keyboard up:
    // a label only goes in once no line still waiting for a higher tier runs under it, so lines never hide behind labels.
    const boxX = (label, dir) => dir < 0 ? label.center - label.width : label.center;
    const fits = x => x >= -padding + 4 && x <= keyboardWidth + padding - 4;
    let waiting = keys.filter(key => key.description !== null).sort((a, b) => a.x - b.x).map(key =>
      ({ key, text: key.description, width: metrics.advanceWidth(key.description) + 12, center: key.x + key.w / 2 }));
    const labels = [];
    for (let tier = 0; waiting.length > 0; tier++) {
      const placed = [];
      for (const label of waiting) {
        const outward = label.center < keyboardWidth / 2 ? [-1, 1] : [1, -1];
        const dirs = [...outward.filter(dir => fits(boxX(label, dir)) && fits(boxX(label, dir) + label.width)), ...outward];
        const dir = dirs.find(dir => {
          const x = boxX(label, dir);
          return waiting.every(other => other === label || other.center === label.center || other.center < x - 4 || other.center > x + label.width + 4)
            && placed.every(other => x + label.width + 6 <= other.x || other.x + other.width + 6 <= x);
        });
        if (dir !== undefined)
          placed.push(Object.assign(label, { tier, x: boxX(label, dir) }));
      }
      waiting = waiting.filter(label => !placed.includes(label));
      labels.push(...placed);
    }
    const tiers = labels.reduce((max, label) => Math.max(max, label.tier + 1), 0);
    const overflow = labels.reduce((max, label) => Math.max(max, -label.x - padding + 4, label.x + label.width - keyboardWidth - padding + 4), 0);

    const top = (others.length > 0 ? tier : 0) + tiers * tier + (tiers > 0 ? 8 : 0);
    for (const label of labels) {
      label.y = top - (label.tier + 1) * tier - 8;
      label.fromY = top + label.key.y + label.key.h / 2;
      label.toY = label.y + tier / 2;
    }

    layout = { keys, labels, others, top, overflow, width: keyboardWidth, height: top + keyboardHeight };
  }

  // qs ipc call keybinds open MODMASK / close
  IpcHandler {
    target: "keybinds"

    function open(modmask: int): void {
      root.modmask = modmask;
      hyprctl.running = true;
    }

    function close(): void {
      root.modmask = 0;
      hyprctl.running = false;
      window.visible = false;
    }
  }

  Process {
    id: hyprctl
    command: ["hyprctl", "-j", "binds"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.modmask === 0)
          return;
        root.binds = JSON.parse(text);
        root.build();
        window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
        window.visible = true;
      }
    }
  }

  FontMetrics {
    id: metrics
    font.family: Theme.font
    font.pixelSize: root.fontSize
  }

  PanelWindow {
    id: window
    visible: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "workstation-keybinds"
    anchors.bottom: true
    margins.bottom: 32
    mask: Region {}
    implicitWidth: root.layout.width + (root.padding + root.layout.overflow) * 2
    implicitHeight: root.layout.height + root.padding * 2
    color: "transparent"

    Rectangle {
      anchors.fill: parent
      radius: 12
      color: Qt.alpha(Theme.background, 0.6)
    }

    Item {
      x: root.padding + root.layout.overflow
      y: root.padding
      width: root.layout.width
      height: root.layout.height

      Canvas {
        id: lines
        anchors.fill: parent
        anchors.leftMargin: -root.padding - root.layout.overflow
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: -root.padding
        anchors.bottomMargin: -root.padding
        property var labels: root.layout.labels
        onLabelsChanged: requestPaint()
        onPaint: {
          const ctx = getContext("2d");
          ctx.reset();
          ctx.translate(root.padding + root.layout.overflow, root.padding);
          ctx.strokeStyle = Theme.accent;
          ctx.lineWidth = 1;
          ctx.beginPath();
          for (const label of labels) {
            ctx.moveTo(label.center, label.fromY);
            ctx.lineTo(label.center, label.toY);
          }
          ctx.stroke();
        }
      }

      Repeater {
        model: root.layout.keys

        Rectangle {
          required property var modelData
          x: modelData.x
          y: root.layout.top + modelData.y
          width: modelData.w
          height: modelData.h
          radius: 4
          color: modelData.description !== null || modelData.held ? Theme.accent : "transparent"
          border.width: 1
          border.color: Theme.accent

          Label {
            anchors.centerIn: parent
            text: parent.modelData.text
            color: parent.modelData.description !== null || parent.modelData.held ? Theme.background : Theme.muted
            font.pixelSize: parent.height < 24 ? root.fontSize - 3 : root.fontSize
          }
        }
      }

      Repeater {
        model: root.layout.labels

        Rectangle {
          required property var modelData
          x: modelData.x
          y: modelData.y + 2
          width: modelData.width
          height: root.tier - 4
          radius: 4
          color: Theme.accent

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
        anchors.top: parent.top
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
