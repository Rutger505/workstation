import QtQuick
import qs.common

Module {
  required property Script script
  // class → color, the first match wins
  property var colors: ({})

  text: script.text
  tooltip: script.tooltip
  color: colors[Object.keys(colors).find(name => script.classes.includes(name))] ?? Theme.text
}
