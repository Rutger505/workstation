import QtQuick
import qs.common

// The questions bin/workstation-wifi asks: a password, or a whole enterprise login
FocusScope {
  id: root
  required property var form
  property var values: ({})
  signal submitted(values: var)
  signal cancelled

  implicitHeight: content.implicitHeight

  function row(index: int): Item {
    return rows.itemAt(index);
  }

  function step(from: int, by: int): void {
    row((from + by + rows.count) % rows.count).forceActiveFocus();
  }

  function submit(): void {
    const missing = form.fields.findIndex(field => field.required && field.choices.length === 0 && !values[field.key]);
    if (missing >= 0)
      row(missing).forceActiveFocus();
    else
      submitted(values);
  }

  Component.onCompleted: {
    values = form.fields.reduce((all, field) => Object.assign(all, { [field.key]: field.value }), {});
    const empty = form.fields.findIndex(field => field.required && !field.value);
    row(Math.max(0, empty)).forceActiveFocus();
  }

  Column {
    id: content
    width: parent.width
    spacing: 6

    MenuLabel {
      x: 8
      width: parent.width - 16
      text: root.form.title
      font.bold: true
      elide: Text.ElideRight
    }

    Repeater {
      id: rows
      model: root.form.fields

      FocusScope {
        id: field
        required property var modelData
        required property int index
        readonly property bool choice: modelData.choices.length > 0
        property string value: modelData.value
        x: 8
        width: content.width - 16
        height: input.implicitHeight + 14
        onValueChanged: root.values[modelData.key] = value

        function cycle(by: int): void {
          const choices = modelData.choices;
          value = choices[(choices.indexOf(value) + by + choices.length) % choices.length];
        }

        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
            root.step(index, 1);
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
            root.step(index, -1);
          else if (event.key === Qt.Key_Escape)
            root.cancelled();
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            root.submit();
          else if (choice && (event.key === Qt.Key_Right || event.key === Qt.Key_Space))
            cycle(1);
          else if (choice && event.key === Qt.Key_Left)
            cycle(-1);
          else
            return;
          event.accepted = true;
        }

        MenuLabel {
          id: label
          width: Math.max(...root.form.fields.map(other => other.label.length)) * metrics.averageCharacterWidth + 12
          anchors.verticalCenter: parent.verticalCenter
          text: field.modelData.label
          color: Theme.muted
        }

        Rectangle {
          anchors.left: label.right
          anchors.right: parent.right
          height: parent.height
          radius: Theme.innerRadius
          color: Theme.background
          border.color: field.activeFocus ? Theme.accent : Theme.border

          TextInput {
            id: input
            focus: true
            x: 8
            width: parent.width - 16
            anchors.verticalCenter: parent.verticalCenter
            visible: !field.choice
            text: field.modelData.value
            echoMode: field.modelData.secret ? TextInput.Password : TextInput.Normal
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.menuFontSize
            clip: true
            onTextEdited: field.value = text

            MenuLabel {
              visible: input.text === "" && !field.modelData.required
              text: "optional"
              color: Theme.muted
            }
          }

          MenuLabel {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: field.choice
            text: "‹ " + field.value + " ›"
          }

          MouseArea {
            anchors.fill: parent
            enabled: field.choice
            onClicked: {
              field.forceActiveFocus();
              field.cycle(1);
            }
          }
        }
      }
    }

    MenuLabel {
      x: 8
      width: parent.width - 16
      visible: text !== ""
      text: root.form.note
      color: Theme.yellow
      wrapMode: Text.Wrap
    }
  }

  FontMetrics {
    id: metrics
    font.family: Theme.font
    font.pixelSize: Theme.menuFontSize
  }
}
