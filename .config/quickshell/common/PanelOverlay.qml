import QtQuick
import Quickshell
import Quickshell.Wayland

// A Panel in the middle of the focused screen, its children in a column. Takes the keyboard; Escape or a click next to it closes it
PanelWindow {
  id: root
  // Layer namespace: workstation-<name>
  required property string name
  property int columns
  property real panelWidth: columns * fontMetrics.averageCharacterWidth + 40
  property real maxWidth: 0.6
  // Gets the keyboard on opening; an input of its own handles Escape itself
  property Item input: keys
  readonly property alias metrics: fontMetrics
  property alias spacing: content.spacing
  default property alias content: content.data
  signal opening()
  signal closing()
  signal keyPressed(event: var)

  function open(): void {
    opening();
    screen = Focused.screen;
    visible = true;
  }

  function close(): void {
    closing();
    visible = false;
  }

  function toggle(): void {
    if (visible)
      close();
    else
      open();
  }

  visible: false
  anchors.top: true
  anchors.bottom: true
  anchors.left: true
  anchors.right: true
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "workstation-" + name
  color: "transparent"
  onVisibleChanged: if (visible) input.forceActiveFocus()

  FontMetrics {
    id: fontMetrics
    font.family: Theme.font
    font.pixelSize: Theme.menuFontSize
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.close()
  }

  Panel {
    anchors.centerIn: parent
    width: Math.min(root.panelWidth, root.width * root.maxWidth)
    height: content.implicitHeight + 20
    // A large display scale leaves less room than the display panel needs to undo it
    scale: Math.min(1, (root.height - 20) / height)

    MouseArea {
      anchors.fill: parent
    }

    Item {
      id: keys
      Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
          event.accepted = true;
          root.close();
        } else {
          root.keyPressed(event);
        }
      }
    }

    Column {
      id: content
      x: 10
      y: 10
      width: parent.width - 20
      spacing: 6
    }
  }
}
