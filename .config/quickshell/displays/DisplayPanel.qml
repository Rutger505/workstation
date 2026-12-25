import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import "layout.js" as Layout

// Settings are saved and applied by hypr/monitors.lua, brightness by bin/workstation-monitor-brightness
Scope {
  id: root
  readonly property var workspaceIds: [1, 2, 3, 4, 5, 6, 7, 8, 9]
  readonly property var choices: [
    { value: "extend", text: "Extend" },
    { value: "mirror", text: "Mirror" },
    { value: "only", text: "Only" },
    { value: "disable", text: "Off" }
  ]
  property var displays: []
  property var owners: ({})
  property var savedChoices: ({})
  property var brightness: ({})
  readonly property int minimumBrightness: /^(eDP|LVDS|DSI)-/.test(display?.name ?? "") ? 5 : 1
  property string selected
  property string row
  property bool opening
  property string choiceCursor
  // Scale, refresh rate and layout wait for the last step, so stepping through them doesn't switch modes every time
  property var pending: ({})
  readonly property var display: displays.find(display => display.name === selected) ?? displays[0] ?? null
  readonly property bool multiple: displays.length > 1
  readonly property var extended: displays.filter(display => display.extended)
  readonly property var rows: [
    ...(display && !display.disabled ? ["brightness", ...(display.mirror ? [] : ["scale"]), "refresh"] : []),
    ...(multiple ? ["layout", "choice"] : []),
    ...(display?.mirror && extended.length > 1 ? ["mirror"] : []),
    ...(extended.length > 1 ? workspaceIds.map(id => `workspace ${id}`) : [])
  ]
  // Older saved choices say where it goes (right, left, above)
  readonly property string choice: {
    const saved = savedChoices[display?.description || display?.name];
    return ["mirror", "only", "disable"].includes(saved) ? saved : "extend";
  }
  readonly property var layout: pending.layout ?? extended.map(display => ({
        name: display.name,
        x: display.x,
        y: display.y,
        w: display.logicalWidth,
        h: display.logicalHeight,
        scale: display.scale
      }))

  readonly property var scales: display ? cleanScales(display.width, display.height) : []
  readonly property int scaleIndex: nearest(scales, pending.scale ?? display?.scale ?? 1)
  readonly property var rates: display ? display.rates : []
  readonly property int rateIndex: nearest(rates, pending.rate ?? display?.rate ?? 60)

  // Hyprland takes scales in 1/120 steps, and only ones that leave whole logical pixels
  function cleanScales(width: int, height: int): var {
    const scales = [];
    for (let step = 60; step <= 360; step++) {
      if (width * 120 % step === 0 && height * 120 % step === 0)
        scales.push(step / 120);
    }
    return scales;
  }

  function nearest(values: var, value: real): int {
    return values.reduce((best, candidate, i) => Math.abs(candidate - value) < Math.abs(values[best] - value) ? i : best, 0);
  }

  function parseDisplay(monitor: var, monitors: var): var {
    const mirror = monitor.mirrorOf !== "none";
    const sideways = monitor.transform % 2 === 1;
    const resolution = `${monitor.width}x${monitor.height}`;
    // hyprctl rounds it to two decimals
    const scales = cleanScales(monitor.width, monitor.height);
    const scale = scales[nearest(scales, monitor.scale)];
    const rates = monitor.availableModes.map(mode => mode.match(/^(\d+x\d+)@([\d.]+)/)).filter(match => match?.[1] === resolution).map(match => Number(match[2]));
    return {
      name: monitor.name,
      description: monitor.description,
      model: monitor.model,
      disabled: monitor.disabled,
      mirror,
      mirrorOf: monitors.find(other => String(other.id) === monitor.mirrorOf)?.name ?? "",
      extended: !monitor.disabled && !mirror,
      focused: monitor.focused,
      width: monitor.width,
      height: monitor.height,
      resolution,
      x: monitor.x,
      y: monitor.y,
      logicalWidth: (sideways ? monitor.height : monitor.width) / scale,
      logicalHeight: (sideways ? monitor.width : monitor.height) / scale,
      scale,
      rate: monitor.refreshRate,
      rates: [...new Set(rates)].sort((a, b) => a - b)
    };
  }

  function select(name: string): void {
    applyPending();
    pending = pending.layout ? { layout: pending.layout } : {};
    selected = name;
    choiceCursor = choice;
  }

  function step(values: var, index: int, by: int): real {
    return values[Math.max(0, Math.min(values.length - 1, index + by))];
  }

  function stepScale(by: int): void {
    const scale = step(scales, scaleIndex, by);
    const change = { scale };
    if (display.extended && layout.length > 1)
      change.layout = Layout.resized(layout, display.name, {
        w: display.logicalWidth * display.scale / scale,
        h: display.logicalHeight * display.scale / scale,
        scale
      });
    pending = Object.assign({}, pending, change);
    applyTimer.restart();
  }

  function stepRate(by: int): void {
    if (rates.length === 0)
      return;
    pending = Object.assign({}, pending, { rate: step(rates, rateIndex, by) });
    applyTimer.restart();
  }

  function nudge(dx: int, dy: int): void {
    if (!display.extended || layout.length < 2)
      return;
    pending = Object.assign({}, pending, { layout: Layout.nudged(layout, display.name, dx * 10, dy * 10) });
    applyTimer.restart();
  }

  function applyPending(): void {
    applyTimer.stop();
    const settings = [];
    if (pending.scale !== undefined)
      settings.push(`scale = '${pending.scale.toFixed(6)}'`);
    if (pending.rate !== undefined)
      settings.push(`mode = '${display.resolution}@${pending.rate}'`);
    if (pending.layout !== undefined) {
      const places = Layout.normalized(pending.layout).map(box => `['${box.name}'] = '${box.x}x${box.y}@${box.scale.toFixed(6)}'`);
      settings.push(`layout = { ${places.join(", ")} }`);
    }
    if (settings.length > 0)
      configure(settings.join(", "));
  }

  function configure(settings: string): void {
    lua(`require('monitors').configure('${display.name}', { ${settings} })`);
  }

  function choose(value: string): void {
    applyPending();
    choiceCursor = value;
    configure(`choice = '${value}'`);
  }

  function mirrorOf(output: string): void {
    displays = displays.map(other => other === display ? Object.assign({}, other, { mirrorOf: output }) : other);
    configure(`mirror = '${output}'`);
  }

  function assign(id: int, output: string): void {
    owners = Object.assign({}, owners, { [id]: output });
    lua(`require('monitors').assign_workspace(${id}, '${output}')`);
  }

  function lua(code: string): void {
    Quickshell.execDetached(["hyprctl", "-q", "eval", code]);
    settle.restart();
  }

  function setBrightness(percent: int): void {
    if (!(display.name in brightness))
      return;
    brightness = Object.assign({}, brightness, { [display.name]: Math.max(minimumBrightness, Math.min(100, percent)) });
    brightnessWriter.queued = Object.assign({}, brightnessWriter.queued, { [display.name]: brightness[display.name] });
    brightnessWriter.next();
  }

  // On the 5% grid, like the brightness keys
  function stepBrightness(by: int): void {
    const percent = brightness[display.name] ?? 0;
    setBrightness(by > 0 ? (Math.floor(percent / 5) + 1) * 5 : (Math.ceil(percent / 5) - 1) * 5);
  }

  function cycle(values: var, value: string, by: int): string {
    return values[Math.max(0, Math.min(values.length - 1, values.indexOf(value) + by))];
  }

  function adjust(by: int): void {
    if (row === "brightness")
      stepBrightness(by);
    else if (row === "scale")
      stepScale(by);
    else if (row === "refresh")
      stepRate(by);
    else if (row === "layout")
      select(cycle(map.boxes.map(box => box.name), display.name, by));
    else if (row === "choice")
      choiceCursor = cycle(choices.map(choice => choice.value), choiceCursor, by);
    else if (row === "mirror") {
      const output = cycle(extended.map(display => display.name), display.mirrorOf, by);
      if (output !== display.mirrorOf)
        mirrorOf(output);
    } else if (row.startsWith("workspace ")) {
      const id = Number(row.split(" ")[1]);
      const output = cycle(extended.map(display => display.name), owners[id], by);
      if (output !== owners[id])
        assign(id, output);
    }
  }

  function move(by: int): void {
    row = cycle(rows, row, by);
  }

  onRowsChanged: if (!rows.includes(row)) row = rows[0] ?? ""

  // qs ipc call displays toggle
  IpcHandler {
    target: "displays"

    function toggle(): void {
      if (window.visible) {
        window.close();
        return;
      }
      root.selected = Hyprland.focusedMonitor?.name ?? "";
      root.opening = true;
      root.brightness = {};
      window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null;
      window.visible = true;
      state.restart();
      brightnessReader.running = true;
    }
  }

  Timer {
    id: applyTimer
    interval: 500
    onTriggered: root.applyPending()
  }

  // Hyprland applies monitor rules after the eval returned
  Timer {
    id: settle
    interval: 400
    onTriggered: state.restart()
  }

  Connections {
    target: Hyprland

    function onRawEvent(event: HyprlandEvent): void {
      if (!window.visible)
        return;
      if (event.name === "configreloaded" || event.name.startsWith("monitor"))
        settle.restart();
      if (event.name === "monitoradded")
        brightnessReader.running = true;
    }
  }

  Process {
    id: state
    command: ["sh", "-c", `
      jq -n --argjson monitors "$(hyprctl -j monitors all)" --argjson rules "$(hyprctl -j workspacerules)" \\
        --rawfile choices "$(f=\${XDG_STATE_HOME:-$HOME/.local/state}/workstation/monitors; [ -f "$f" ] && echo "$f" || echo /dev/null)" \\
        '{ $monitors, $rules, $choices }'`]
    stdout: StdioCollector {
      onStreamFinished: {
        if (text === "")
          return;
        const { monitors, rules, choices } = JSON.parse(text);
        const saved = {};
        for (const line of choices.split("\n").filter(line => line !== ""))
          saved[line.slice(line.indexOf(" ") + 1)] = line.split(" ")[0];
        root.savedChoices = saved;
        const owners = {};
        for (const rule of rules.filter(rule => rule.enabled && rule.monitor))
          owners[rule.workspaceString] = rule.monitor;
        root.owners = owners;
        root.displays = monitors.filter(monitor => monitor.name !== "FALLBACK").map(monitor => root.parseDisplay(monitor, monitors));
        if (!applyTimer.running && !settle.running)
          root.pending = {};
        root.choiceCursor = root.choice;
        if (root.opening)
          root.row = root.rows[0] ?? "";
        root.opening = false;
      }
    }

    function restart(): void {
      running = false;
      running = true;
    }
  }

  Process {
    id: brightnessReader
    command: ["workstation-monitor-brightness", "list"]
    stdout: SplitParser {
      onRead: line => {
        const [name, percent] = line.split(" ");
        root.brightness = Object.assign({}, root.brightness, { [name]: Number(percent) });
      }
    }
  }

  // One write at a time, DDC/CI is slow: only the newest value per display is kept
  Process {
    id: brightnessWriter
    property var queued: ({})
    onExited: next()

    function next(): void {
      const name = Object.keys(queued)[0];
      if (running || name === undefined)
        return;
      command = ["workstation-monitor-brightness", "set", name, String(queued[name])];
      const rest = Object.assign({}, queued);
      delete rest[name];
      queued = rest;
      running = true;
    }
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
    WlrLayershell.namespace: "workstation-displays"
    color: "transparent"
    onVisibleChanged: if (visible) keys.forceActiveFocus()

    function close(): void {
      root.applyPending();
      visible = false;
    }

    MouseArea {
      anchors.fill: parent
      onClicked: window.close()
    }

    Panel {
      anchors.centerIn: parent
      width: Math.min(30 * Theme.menuFontSize, window.width * 0.9)
      height: content.implicitHeight + 20
      // A large display scale leaves less room than the panel needs to undo it
      scale: Math.min(1, (window.height - 20) / height)

      MouseArea {
        anchors.fill: parent
      }

      Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
          const shift = root.row === "layout" && (event.modifiers & Qt.ShiftModifier);
          if (shift && (event.key === Qt.Key_Down || event.key === Qt.Key_J))
            root.nudge(0, 1);
          else if (shift && (event.key === Qt.Key_Up || event.key === Qt.Key_K))
            root.nudge(0, -1);
          else if (shift && (event.key === Qt.Key_Left || event.key === Qt.Key_H))
            root.nudge(-1, 0);
          else if (shift && (event.key === Qt.Key_Right || event.key === Qt.Key_L))
            root.nudge(1, 0);
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
            root.move(1);
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
            root.move(-1);
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H)
            root.adjust(-1);
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_L)
            root.adjust(1);
          else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.row === "choice" && root.choiceCursor !== "")
            root.choose(root.choiceCursor);
          else if (event.key === Qt.Key_Escape)
            window.close();
          else
            return;
          event.accepted = true;
        }
      }

      Column {
        id: content
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 4

        Item {
          width: parent.width
          height: Theme.menuFontSize + 15

          MenuLabel {
            x: 8
            width: parent.width - resolution.width - 24
            anchors.verticalCenter: parent.verticalCenter
            text: root.display ? `${root.display.name}  ${root.display.model}` : ""
            font.bold: true
            elide: Text.ElideRight
          }

          MenuLabel {
            id: resolution
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: !root.display ? "" : root.display.disabled ? "off" : root.display.resolution
            color: Theme.muted
          }
        }

        SettingRow {
          id: brightnessRow
          readonly property bool known: root.display !== null && root.display.name in root.brightness
          visible: root.rows.includes("brightness")
          label: "Brightness"
          current: root.row === "brightness"

          Slider {
            minimum: root.minimumBrightness
            visible: brightnessRow.known
            percent: root.brightness[root.display?.name] ?? 0
            onMoved: percent => {
              root.row = "brightness";
              root.setBrightness(percent);
            }
          }

          MenuLabel {
            visible: !brightnessRow.known
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: brightnessReader.running ? "…" : "not supported"
            color: Theme.muted
          }
        }

        SettingRow {
          visible: root.rows.includes("scale")
          label: "Scale"
          current: root.row === "scale"

          Stepper {
            text: String(Number((root.scales[root.scaleIndex] ?? 1).toFixed(2)))
            canDecrease: root.scaleIndex > 0
            canIncrease: root.scaleIndex < root.scales.length - 1
            onStepped: step => {
              root.row = "scale";
              root.stepScale(step);
            }
          }
        }

        SettingRow {
          visible: root.rows.includes("refresh")
          label: "Refresh rate"
          current: root.row === "refresh"

          Stepper {
            text: Number((root.rates[root.rateIndex] ?? root.display?.rate ?? 0).toFixed(2)) + " Hz"
            canDecrease: root.rateIndex > 0
            canIncrease: root.rateIndex < root.rates.length - 1
            onStepped: step => {
              root.row = "refresh";
              root.stepRate(step);
            }
          }
        }

        Rectangle {
          visible: root.multiple
          width: parent.width
          height: 14 * Theme.menuFontSize
          radius: Theme.innerRadius
          color: Theme.background
          border.width: 1
          border.color: root.row === "layout" ? Theme.accent : "transparent"

          LayoutMap {
            id: map
            anchors.fill: parent
            anchors.margins: 8
            displays: root.displays
            layout: root.layout
            selected: root.display?.name ?? ""
            onPicked: name => {
              root.row = "layout";
              root.select(name);
            }
            onArranged: layout => {
              root.pending = Object.assign({}, root.pending, { layout });
              root.applyPending();
            }
          }
        }

        SettingRow {
          visible: root.multiple
          label: "Use as"
          current: root.row === "choice"

          Choices {
            options: root.choices
            value: root.choice
            cursor: root.row === "choice" ? root.choiceCursor : ""
            onPicked: value => {
              root.row = "choice";
              root.choose(value);
            }
          }
        }

        SettingRow {
          visible: root.rows.includes("mirror")
          label: "Mirror of"
          current: root.row === "mirror"

          Choices {
            options: root.extended.map(display => ({ value: display.name, text: display.name }))
            value: root.display?.mirrorOf ?? ""
            onPicked: output => {
              root.row = "mirror";
              root.mirrorOf(output);
            }
          }
        }

        MenuLabel {
          visible: root.extended.length > 1
          x: 8
          topPadding: 6
          text: "Workspaces"
          color: Theme.accent
          font.bold: true
        }

        Repeater {
          model: root.extended.length > 1 ? root.workspaceIds : []

          SettingRow {
            id: workspace
            required property int modelData
            label: String(modelData)
            current: root.row === `workspace ${modelData}`

            Choices {
              options: root.extended.map(display => ({ value: display.name, text: display.name }))
              value: root.owners[workspace.modelData] ?? ""
              onPicked: output => {
                root.row = `workspace ${workspace.modelData}`;
                root.assign(workspace.modelData, output);
              }
            }
          }
        }

        MenuLabel {
          x: 8
          width: parent.width - 16
          topPadding: 4
          text: (root.row === "layout" ? "↑↓ row · ←→ select · drag or shift+arrows to move" : root.row === "choice" ? "↑↓ row · ←→ change · enter apply" : "↑↓ row · ←→ change") + " · esc close"
          color: Theme.muted
          font.pixelSize: Theme.menuFontSize - 2
          wrapMode: Text.Wrap
        }
      }
    }
  }
}
