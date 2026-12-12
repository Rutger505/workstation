import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.common

Scope {
  id: root
  readonly property AuthFlow flow: agent.flow

  PolkitAgent {
    id: agent
  }

  Connections {
    target: root.flow

    function onAuthenticationFailed() {
      password.text = "";
    }
  }

  PanelWindow {
    visible: agent.isActive
    screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? null
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "workstation-polkit"
    color: Qt.alpha(Theme.background, 0.6)
    onVisibleChanged: {
      password.text = "";
      if (visible)
        password.forceActiveFocus();
    }

    Rectangle {
      anchors.centerIn: parent
      width: 420
      height: content.implicitHeight + 40
      color: Theme.surface
      border.width: 2
      border.color: Theme.accent

      Column {
        id: content
        x: 20
        y: 20
        width: parent.width - 40
        spacing: 12

        Label {
          text: "Authentication required"
          font.bold: true
        }

        Label {
          width: parent.width
          text: root.flow?.message ?? ""
          wrapMode: Text.Wrap
        }

        Row {
          visible: (root.flow?.identities.length ?? 0) > 1
          spacing: 6

          Repeater {
            model: root.flow?.identities ?? []

            MouseArea {
              required property var modelData
              readonly property bool selected: modelData === root.flow?.selectedIdentity
              implicitWidth: name.implicitWidth + 16
              implicitHeight: name.implicitHeight + 8
              onClicked: {
                root.flow.selectedIdentity = modelData;
                password.forceActiveFocus();
              }

              Rectangle {
                anchors.fill: parent
                color: parent.selected ? Theme.border : Theme.background
                border.color: parent.selected ? Theme.accent : Theme.border
              }

              Label {
                id: name
                anchors.centerIn: parent
                text: parent.modelData.displayName
              }
            }
          }
        }

        Rectangle {
          width: parent.width
          height: password.implicitHeight + 16
          color: Theme.background
          border.color: password.activeFocus ? Theme.accent : Theme.border

          TextInput {
            id: password
            x: 8
            width: parent.width - 16
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            readOnly: !(root.flow?.isResponseRequired ?? false)
            echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            clip: true
            onAccepted: if (!readOnly) root.flow.submit(text)
            Keys.onEscapePressed: root.flow.cancelAuthenticationRequest()

            Label {
              visible: password.text === ""
              text: root.flow?.isResponseRequired ? root.flow.inputPrompt : "Checking..."
              color: Theme.muted
            }
          }
        }

        Label {
          width: parent.width
          readonly property bool error: (root.flow?.supplementaryIsError ?? false) || (root.flow?.failed ?? false)
          visible: text !== ""
          text: root.flow?.supplementaryMessage || (root.flow?.failed ? "Wrong password, try again" : "")
          color: error ? Theme.red : Theme.muted
          wrapMode: Text.Wrap
        }
      }
    }
  }
}
