import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// Keyboard and mouse with the binds of the held modifiers on their keys, shown by hypr/keybinds.lua
Scope {
  id: root
  readonly property int unitX: 72
  readonly property int unitY: 61
  readonly property int functionRow: 36
  readonly property int gap: 4
  readonly property int padding: 18
  readonly property int mouseGap: 48
  readonly property int fontSize: 10
  property bool active
  property int modmask
  property var bound: ({})
  property var plates: []
  readonly property var plated: new Set(plates.reduce((ids, plate) => ids.concat(plate.ids), []))

  // Scheme of hypr/bindings.lua
  readonly property var layers: ({ 64: "Windows", 65: "Apps", 68: "System" })
  readonly property var arrows: ({ left: "←", down: "↓", up: "↑", right: "→" })

  // US ANSI laptop without numpad: [keysym, label, width]; "mod:<modmask bit>" for modifiers (only the left one is used),
  // an array for stacked half-height keys, an empty label without keysym for a gap
  readonly property real fkey: 14 / 15
  readonly property var rows: [
    [["Escape", "Esc", fkey], ...[0, 4, 8].map(start => [["", "", 0.25],
      ...Array.from({ length: 4 }, (_, i) => [`F${start + i + 1}`, `F${start + i + 1}`, fkey])]).reduce((a, b) => a.concat(b)), ["", "", 0.25],
      ["Print", "PrtSc", fkey], ["Delete", "Del", fkey]],
    [["grave", "`"], ..."1234567890".split("").map(c => [c, c]), ["minus", "-"], ["equal", "="], ["BackSpace", "Bksp", 2]],
    [["Tab", "Tab", 1.5], ..."QWERTYUIOP".split("").map(c => [c, c]), ["bracketleft", "["], ["bracketright", "]"], ["backslash", "\\", 1.5]],
    [["Caps_Lock", "Caps", 1.75], ..."ASDFGHJKL".split("").map(c => [c, c]), ["semicolon", ";"], ["apostrophe", "'"], ["Return", "Enter", 2.25]],
    [["mod:1", "Shift", 2.25], ..."ZXCVBNM".split("").map(c => [c, c]), ["comma", ","], ["period", "."], ["slash", "/"], ["mod:1", "Shift", 2.75]],
    [["mod:4", "Ctrl", 1.25], ["", "Fn"], ["mod:64", "Super", 1.25], ["mod:8", "Alt", 1.25], ["space", "Space", 5.25], ["mod:8", "Alt"], ["mod:4", "Ctrl"],
      ["Left", "←"], [["Up", "↑"], ["Down", "↓"]], ["Right", "→"]]
  ]

  readonly property var keys: {
    const keys = [];
    const seenMods = new Set();
    let y = 0;
    rows.forEach((row, r) => {
      const height = (r === 0 ? functionRow : unitY) - gap;
      let x = 0;
      for (const [id, label, width = 1] of row) {
        const parts = Array.isArray(id) ? [id, label] : [[id, label]];
        const h = (height - gap * (parts.length - 1)) / parts.length;
        parts.forEach(([part, text], i) => {
          if (part === "" && text === "")
            return;
          const key = { id: part.toUpperCase(), row: r, x, y: y + i * (h + gap), w: width * unitX - gap, h, text, mod: 0, half: parts.length > 1 };
          if (part.startsWith("mod:")) {
            key.id = "";
            key.mod = seenMods.has(part) ? 0 : Number(part.slice(4));
            seenMods.add(part);
          }
          keys.push(key);
        });
        x += width * unitX;
      }
      y += height + gap;
    });
    return keys;
  }
  readonly property real keyboardWidth: 15 * unitX - gap
  readonly property real keyboardHeight: functionRow + 5 * unitY - gap

  function build(binds: var): void {
    const bound = {};
    for (const bind of binds) {
      if (bind.modmask === modmask && bind.submap === "" && bind.key !== "" && !(bind.key.toUpperCase() in bound))
        bound[bind.key.toUpperCase()] = bind.description;
    }
    root.plates = group(bound);
    root.bound = bound;
  }

  // Neighbouring keys whose descriptions differ only in the last word (workspaces, directions) become one wide key
  function group(bound: var): var {
    const plates = [];
    let run = null;
    for (const key of keys) {
      const words = (bound[key.id] ?? "").split(" ");
      const last = words.pop();
      const label = words.join(" ");
      if (label === "" || key.half || run?.label !== label || run.row !== key.row) {
        run = { label, row: key.row, y: key.y, h: key.h, x: key.x, ids: [], caps: [] };
        plates.push(run);
      }
      run.ids.push(key.id);
      run.w = key.x + key.w - run.x;
      run.caps.push({ text: last in arrows ? `${key.text} ${arrows[last]}` : key.text, x: key.x - run.x });
    }
    return plates.filter(plate => plate.label !== "" && plate.ids.length > 2);
  }

  function modLabel(bit: int): string {
    if ((modmask & bit) === 0)
      return layers[modmask | bit] ? `+ ${layers[modmask | bit]}` : "";
    return bit !== 64 || modmask === 64 ? layers[modmask] ?? "" : "";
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
          window.screen = Focused.screen;
          window.visible = true;
        }
      }
    }
  }

  component Cap: Rectangle {
    property bool lit
    radius: Theme.innerRadius
    color: Qt.alpha(Theme.accent, lit ? 0.2 : 0)
    border.width: 1
    border.color: lit ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.muted, 0.28)

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }
    Behavior on opacity { NumberAnimation { duration: 120 } }
  }

  component CapLabel: Label {
    font.pixelSize: root.fontSize
    lineHeight: 12
    lineHeightMode: Text.FixedHeight
  }

  component ActionLabel: CapLabel {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 4; rightMargin: 2; bottomMargin: 3 }
    wrapMode: Text.WordWrap
    maximumLineCount: 3
    elide: Text.ElideRight
  }

  PanelWindow {
    id: window
    visible: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "workstation-keybinds"
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}
    color: "transparent"

    // Tinted backdrop, blurred by Hyprland's layer rule for this namespace (hypr/rules.lua); the same size for every combo
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 32
      width: root.keyboardWidth + mouse.width + root.mouseGap + 2 * root.padding
      height: root.keyboardHeight + 2 * root.padding
      transformOrigin: Item.Bottom
      scale: Math.min(Theme.textScale, (window.width - 2 * Theme.barMargin) / width)
      radius: Theme.radius
      color: Qt.alpha(Theme.background, 0.84)

      Item {
        x: root.padding
        y: root.padding

        Repeater {
          model: root.keys

          Cap {
            id: key
            required property var modelData
            readonly property string description: root.bound[modelData.id] ?? ""
            readonly property bool held: (root.modmask & modelData.mod) !== 0
            readonly property string action: modelData.mod !== 0 ? root.modLabel(modelData.mod)
              : Object.values(root.arrows).includes(modelData.text) ? description.split(" ")[0] : description
            readonly property color capColor: held ? Theme.background : lit || action !== "" ? Qt.lighter(Theme.accent, 1.15) : Qt.lighter(Theme.muted, 1.15)
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            lit: description !== ""
            opacity: root.plated.has(modelData.id) ? 0 : 1

            Binding on color {
              when: key.held
              value: Theme.accent
            }
            Binding on border.color {
              when: key.held || (key.modelData.mod !== 0 && key.action !== "")
              value: Theme.accent
            }

            CapLabel {
              x: 4
              y: key.modelData.half ? (parent.height - height) / 2 : 3
              text: key.modelData.text
              color: key.capColor
              font.bold: key.lit || key.held || key.action !== ""

              Behavior on color { ColorAnimation { duration: 120 } }
            }

            ActionLabel {
              text: key.action
              color: key.modelData.mod !== 0 ? key.capColor : Theme.text
              font.pixelSize: key.modelData.row === 0 ? root.fontSize - 1 : root.fontSize
              anchors.leftMargin: key.modelData.row === 0 ? 3 : 4
              anchors.rightMargin: key.modelData.row === 0 ? 0 : 2
              anchors.bottomMargin: key.modelData.half ? (key.height - height) / 2 : key.modelData.row === 0 ? 2 : 3
              horizontalAlignment: key.modelData.half ? Text.AlignRight : Text.AlignLeft
            }
          }
        }

        Repeater {
          model: root.plates

          Cap {
            id: plate
            required property var modelData
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            lit: true

            NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

            Repeater {
              model: plate.modelData.caps

              CapLabel {
                required property var modelData
                x: modelData.x + 4
                y: 3
                text: modelData.text
                color: Qt.lighter(Theme.accent, 1.15)
                font.bold: true
              }
            }

            ActionLabel { text: plate.modelData.label }
          }
        }
      }

      Item {
        id: mouse
        anchors { right: parent.right; rightMargin: root.padding; verticalCenter: parent.verticalCenter }
        width: 120
        height: 216

        Repeater {
          model: ["MOUSE:272", "MOUSE:273"]

          Cap {
            id: button
            required property string modelData
            required property int index
            readonly property string description: root.bound[modelData] ?? ""
            x: index * (width + root.gap)
            width: (mouse.width - root.gap) / 2
            height: 91
            topLeftRadius: index === 0 ? 38 : radius
            topRightRadius: index === 1 ? 38 : radius
            lit: description !== ""

            ActionLabel { text: button.description }
          }
        }

        Cap {
          y: 91 + root.gap
          width: mouse.width
          height: mouse.height - y
          bottomLeftRadius: 54
          bottomRightRadius: 54
        }
      }
    }
  }
}
