import QtQuick
import qs.common

// The script's text starts with the icon; the first percentage in it fills the outline
Module {
  id: root
  required property Script script
  property color tint: Theme.accent
  // class → color, the first match wins
  property var colors: ({})
  readonly property var stateColor: colors[Object.keys(colors).find(name => script.classes.includes(name))]
  readonly property var parts: script.text.match(/^(\S*)\s*(.*)$/u)
  readonly property var percentage: parts[2].match(/(\d+)%/)

  icon: parts[1]
  // A battery level icon next to its percentage says the same as the outline; the charging ones stay
  text: parts[2].replace(/[\u{F0079}-\u{F0082}] /u, "")
  percent: percentage ? Number(percentage[1]) : -1
  tooltip: script.tooltip
  color: stateColor ?? tint
  textColor: stateColor ?? Theme.text
}
