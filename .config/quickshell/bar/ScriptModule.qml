import QtQuick
import qs.common

Module {
  required property Script script
  property var colors: ({})

  text: script.text
  tooltip: script.tooltip
  color: colors[script.cls] ?? Theme.text
}
