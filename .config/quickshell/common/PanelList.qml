import QtQuick

// Rows of a panel: { item }, { header } or { note }. A click selects and activates an item, the wheel moves the selection
ListView {
  id: root
  required property var rows
  required property int currentRow
  required property int rowHeight
  // item → text left and right
  required property var label
  required property var detail
  signal activated(item: var)
  signal moved(step: int)

  width: parent.width
  height: Math.min(rows.length, 14) * rowHeight
  clip: true
  interactive: false
  model: rows
  currentIndex: currentRow
  onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

  delegate: Rectangle {
    id: row
    required property var modelData
    required property int index
    readonly property var item: modelData.item ?? null
    readonly property bool selected: index === root.currentRow
    width: root.width
    height: root.rowHeight
    radius: Theme.innerRadius
    color: selected ? Theme.accent : "transparent"

    MenuLabel {
      x: 8
      anchors.verticalCenter: parent.verticalCenter
      visible: !row.item
      text: row.modelData.header ?? row.modelData.note ?? ""
      color: row.modelData.header ? Theme.accent : Theme.muted
      font.bold: !!row.modelData.header
    }

    MenuLabel {
      x: 16
      width: parent.width - x - detailLabel.width - 16
      anchors.verticalCenter: parent.verticalCenter
      visible: row.item !== null
      text: row.item ? root.label(row.item) : ""
      color: row.selected ? Theme.background : Theme.text
      elide: Text.ElideRight
    }

    MenuLabel {
      id: detailLabel
      anchors.right: parent.right
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      visible: row.item !== null
      text: row.item ? root.detail(row.item) : ""
      color: row.selected ? Theme.background : Theme.muted
    }

    MouseArea {
      anchors.fill: parent
      enabled: row.item !== null
      onClicked: root.activated(row.item)
      onWheel: wheel => root.moved(wheel.angleDelta.y > 0 ? -1 : 1)
    }
  }
}
