import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.common

MouseArea {
  id: root
  required property Notification modelData
  property string summary: modelData?.summary ?? ""
  readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
  readonly property var actions: modelData?.actions.filter(action => action.identifier !== "default") ?? []
  readonly property string icon: {
    const icon = modelData?.image || modelData?.appIcon || "";
    return icon === "" || icon.includes("/") ? icon : Quickshell.iconPath(icon, true);
  }

  width: parent.width
  implicitHeight: content.implicitHeight + 20
  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: mouse => {
    const action = modelData?.actions.find(action => action.identifier === "default");
    if (mouse.button === Qt.LeftButton && action)
      action.invoke();
    else
      modelData?.dismiss();
  }

  Timer {
    id: timer
    // expireTimeout: 0 = never, negative = server default
    running: root.modelData !== null && !root.critical && root.modelData.expireTimeout !== 0
    interval: root.modelData?.expireTimeout > 0 ? root.modelData.expireTimeout * 1000 : 5000
    onTriggered: root.modelData.expire()
  }

  Connections {
    target: root.modelData
    // notify-send -r replaces in place: restart the timeout
    function onSummaryChanged() { timer.restart(); }
    function onBodyChanged() { timer.restart(); }
    function onHintsChanged() { timer.restart(); }
  }

  Panel {
    id: panel
    anchors.fill: parent
    border.color: root.critical ? Theme.red : Theme.accent

    ClippingRectangle {
      id: progressBar
      anchors.fill: parent
      anchors.margins: Theme.borderWidth
      radius: panel.radius - Theme.borderWidth
      color: "transparent"
      readonly property int progress: root.modelData?.hints.value ?? -1
      visible: progress >= 0

      Rectangle {
        width: parent.width * progressBar.progress / 100
        height: parent.height
        color: Theme.border
      }
    }
  }

  Row {
    id: content
    x: 10
    y: 10
    width: parent.width - 20
    spacing: 10

    IconImage {
      visible: root.icon !== ""
      source: root.icon
      implicitSize: 48
    }

    Column {
      width: parent.width - (root.icon !== "" ? 58 : 0)
      spacing: 4

      Label {
        width: parent.width
        text: root.summary
        font.bold: true
        elide: Text.ElideRight
      }

      Label {
        width: parent.width
        visible: text !== ""
        text: root.modelData?.body ?? ""
        textFormat: Text.StyledText
        wrapMode: Text.Wrap
        maximumLineCount: 4
        elide: Text.ElideRight
      }

      Flow {
        id: actionButtons
        width: parent.width
        visible: root.actions.length > 0
        topPadding: 4
        spacing: 6

        Repeater {
          model: root.actions

          MouseArea {
            required property NotificationAction modelData
            implicitWidth: Math.min(label.implicitWidth + 16, actionButtons.width)
            implicitHeight: label.implicitHeight + 8
            hoverEnabled: true
            onClicked: modelData.invoke()

            Rectangle {
              anchors.fill: parent
              radius: Theme.innerRadius
              color: parent.containsMouse ? Theme.border : Theme.background
              border.color: Theme.border
            }

            Label {
              id: label
              anchors.centerIn: parent
              width: parent.width - 16
              text: parent.modelData.text
              elide: Text.ElideRight
            }
          }
        }
      }
    }
  }
}
