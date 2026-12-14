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
  property var layout: ({ keys: [], labels: [], others: [], width: 0, height: 0, top: 0 })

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

    // Everything above the keyboard, so the window grows upwards and the keyboard never moves; each label in the first tier where it fits
    const labels = [];
    const tiers = [];
    for (const key of keys.filter(key => key.description !== null).sort((a, b) => a.x - b.x)) {
      const width = metrics.advanceWidth(key.description) + 10;
      const center = key.x + key.w / 2;
      const x = Math.max(-padding + 4, Math.min(center - width / 2, keyboardWidth + padding - 4 - width));
      let t = tiers.findIndex(end => end + 6 <= x);
      if (t === -1)
        t = tiers.push(0) - 1;
      tiers[t] = x + width;
      labels.push({ key, tier: t, x, width, text: key.description });
    }

    const top = (others.length > 0 ? tier : 0) + tiers.length * tier + (tiers.length > 0 ? 10 : 0);
    for (const label of labels) {
      label.y = top - (label.tier + 1) * tier - 10;
      label.fromX = label.key.x + label.key.w / 2;
      label.fromY = top + label.key.y;
      label.toX = Math.max(label.x + 6, Math.min(label.fromX, label.x + label.width - 6));
      label.toY = label.y + tier - 2;
    }

    layout = { keys, labels, others, top, width: keyboardWidth, height: top + keyboardHeight };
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
    implicitWidth: root.layout.width + root.padding * 2
    implicitHeight: root.layout.height + root.padding * 2
    color: "transparent"

    Rectangle {
      anchors.fill: parent
      radius: 12
      color: Qt.alpha(Theme.background, 0.6)
    }

    Item {
      x: root.padding
      y: root.padding
      width: root.layout.width
      height: root.layout.height

      Canvas {
        id: lines
        anchors.fill: parent
        anchors.margins: -root.padding
        property var labels: root.layout.labels
        onLabelsChanged: requestPaint()
        onPaint: {
          const ctx = getContext("2d");
          ctx.reset();
          ctx.translate(root.padding, root.padding);
          ctx.strokeStyle = Theme.accent;
          ctx.lineWidth = 1;
          ctx.beginPath();
          for (const label of labels) {
            ctx.moveTo(label.fromX, label.fromY);
            ctx.lineTo(label.toX, label.toY);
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

        // Covers the lines of other labels running behind it
        Rectangle {
          required property var modelData
          x: modelData.x
          y: modelData.y + 2
          width: modelData.width
          height: root.tier - 4
          radius: 4
          color: Theme.background
          border.width: 1
          border.color: Qt.alpha(Theme.accent, 0.5)

          Label {
            anchors.centerIn: parent
            text: parent.modelData.text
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
