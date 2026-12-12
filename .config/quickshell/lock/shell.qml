import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.common

ShellRoot {
  id: root
  property string password: ""
  property string status: ""
  readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? null

  PamContext {
    id: pam
    config: "workstation-lock"
    onPamMessage: {
      if (responseRequired) {
        respond(root.password);
      } else {
        root.status = root.status ? root.status + "\n" + message : message;
      }
    }
    onCompleted: result => {
      if (result === PamResult.Success) {
        lock.locked = false;
        Qt.quit();
        return;
      }
      if (!root.status)
        root.status = "Wrong password";
    }
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  WlSessionLock {
    id: lock
    locked: true

    WlSessionLockSurface {
      color: Theme.background

      Column {
        anchors.centerIn: parent
        width: 360
        spacing: 16

        Label {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatTime(clock.date, "HH:mm")
          font.pixelSize: 72
        }

        Label {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatDate(clock.date, "dddd d MMMM")
          color: Theme.muted
        }

        Rectangle {
          width: parent.width
          height: input.implicitHeight + 20
          color: Theme.surface
          border.width: 2
          border.color: pam.active ? Theme.accent : root.status ? Theme.red : Theme.border

          TextInput {
            id: input
            x: 10
            width: parent.width - 20
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            onTextChanged: root.password = text
            readOnly: pam.active
            echoMode: TextInput.Password
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            clip: true
            onAccepted: {
              if (text === "")
                return;
              root.status = "";
              pam.start();
            }

            Connections {
              target: pam
              function onCompleted() {
                input.text = "";
              }
            }

            Label {
              visible: input.text === ""
              text: pam.active ? "Checking..." : "Password"
              color: Theme.muted
            }
          }
        }

        Label {
          width: parent.width
          visible: text !== ""
          text: root.status
          color: Theme.red
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
        }

        Label {
          width: parent.width
          visible: text !== ""
          text: root.player ? [root.player.trackTitle, root.player.trackArtist].filter(s => s).join(" - ") : ""
          color: Theme.muted
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
        }
      }
    }
  }
}
