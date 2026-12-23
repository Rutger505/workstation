import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.common

ShellRoot {
  id: root
  property string password: ""
  property string status: ""
  property Item focusedInput
  readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? null

  function unlock() {
    lock.locked = false;
    unlockConfirmation.running = true;
  }

  // Hyprland drops an unlock it hasn't read yet when the client disconnects, and is slow to read right after a resume
  Process {
    id: unlockConfirmation
    command: ["sh", "-c", "until hyprctl locked | grep -qx false; do sleep 0.1; done"]
    onExited: Qt.quit()
  }

  IpcHandler {
    target: "lock"

    function unlock(): void {
      root.unlock();
    }
  }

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
        root.unlock();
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

  IdleMonitor {
    id: idle
    timeout: 1
    // A fullscreen video behind the lock screen inhibits too
    respectInhibitors: false
  }

  Timer {
    property int seconds
    property real lastTick

    interval: 1000
    repeat: true
    running: idle.isIdle
    onRunningChanged: {
      seconds = 1;
      lastTick = Date.now();
    }
    onTriggered: {
      const now = Date.now();
      // Just resumed: a full 10 s again to start typing
      if (now - lastTick > 5000)
        seconds = 0;
      lastTick = now;
      seconds++;
      if (seconds % 10 === 0)
        Quickshell.execDetached(["workstation-lock-idle"]);
    }
  }

  component WallpaperLabel: Label {
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: Theme.background
      shadowBlur: 0.6
      shadowScale: 1.02
    }
  }

  component Caption: Panel {
    property alias text: label.text
    property alias textColor: label.color

    anchors.horizontalCenter: parent.horizontalCenter
    visible: text !== ""
    width: Math.min(label.implicitWidth + 20, parent.width)
    height: label.implicitHeight + 12
    border.color: Theme.border

    Label {
      id: label
      anchors.centerIn: parent
      width: parent.width - 20
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      maximumLineCount: 4
      elide: Text.ElideRight
    }
  }

  WlSessionLock {
    id: lock
    locked: true

    WlSessionLockSurface {
      id: surface
      color: Theme.background

      // Hyprland can leave every lock surface without keyboard focus (e.g. the focused monitor was unplugged)
      // and only looks again when the mouse moves or a surface commits a frame.
      // Qt drops its focus window when the seat loses its keyboards (suspend) and never restores it when they
      // come back, while keys keep arriving: only forcing focus on the field gets them into it again.
      Timer {
        interval: 250
        repeat: true
        running: !root.focusedInput
        onTriggered: {
          field.Window.window.update();
          input.forceActiveFocus();
        }
      }

      Image {
        anchors.fill: parent
        source: "file://" + Quickshell.env("HOME") + "/.config/workstation/theme/wallpaper"
        fillMode: Image.PreserveAspectCrop
      }

      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: surface.height * 0.25 - height / 2
        spacing: 8

        WallpaperLabel {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatTime(clock.date, "HH:mm")
          font.pixelSize: 96
          font.bold: true
        }

        WallpaperLabel {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatDate(clock.date, "dddd d MMMM")
          font.pixelSize: 20
          font.bold: true
        }
      }

      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: surface.height * 0.75 - field.height / 2
        width: 360
        spacing: 16

        Panel {
          id: field
          width: parent.width
          height: input.implicitHeight + 20
          border.color: pam.active ? Theme.accent : root.status ? Theme.red : Theme.border

          TextInput {
            id: input
            x: 10
            width: parent.width - 20
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            onActiveFocusChanged: {
              if (activeFocus)
                root.focusedInput = input;
              else if (root.focusedInput === input)
                root.focusedInput = null;
            }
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

        Caption {
          text: root.status
          textColor: Theme.red
        }

        Caption {
          text: root.player ? [root.player.trackTitle, root.player.trackArtist].filter(s => s).join(" - ") : ""
        }
      }
    }
  }
}
