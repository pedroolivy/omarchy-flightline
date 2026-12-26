import QtQuick
import Quickshell
import qs.Commons

// tests/shell/run.sh: the bar pill in every state it can show, and what is left
// to read once the shell's components have drawn it.
ShellRoot {
  id: test

  readonly property string plane: "󰀝"
  readonly property var cases: [
    { name: "count unknown", count: -1, reads: plane },
    { name: "one digit", count: 4, reads: "4 " + plane },
    { name: "two digits", count: 12, reads: "12 " + plane },
    { name: "three digits", count: 137, reads: "137 " + plane },
    { name: "emergency", count: 137, squawk: "7700", reads: "7700 " + plane },
    { name: "vertical bar", count: 137, vertical: true, reads: plane },
    { name: "emergency on a vertical bar", count: 137, vertical: true, squawk: "7700", reads: plane }
  ]
  // The smallest text the shell itself draws.
  readonly property int readablePx: Style.font.caption

  // Every text on show under `item`, with its size as drawn on the pill.
  function drawnTexts(item, pill) {
    if (!item.visible) return []
    var out = []
    if (item instanceof Text && item.text !== "") {
      var top = pill.mapFromItem(item, 0, 0)
      var bottom = pill.mapFromItem(item, 0, item.font.pixelSize)
      out.push({ text: item.text, color: item.color, px: Math.hypot(bottom.x - top.x, bottom.y - top.y) })
    }
    for (var i = 0; i < item.children.length; i++) out = out.concat(drawnTexts(item.children[i], pill))
    return out
  }

  function check(slot) {
    var c = slot.modelData
    var texts = drawnTexts(slot.pill, slot.pill)
    // The shell decides on which side of the plane the number goes.
    var reads = texts.map(function(t) { return t.text }).join(" ").split(" ").sort().join(" ")
    var px = Math.min.apply(null, texts.map(function(t) { return t.px }))
    var color = c.squawk ? slot.bar.urgent : slot.bar.barForeground
    var ok = reads === c.reads && px >= readablePx
      && texts.every(function(t) { return Qt.colorEqual(t.color, color) })
    return (ok ? "ok   " : "FAIL ") + c.name + ": " + texts.map(function(t) {
      return "\"" + t.text + "\" at " + t.px.toFixed(1) + " px in " + t.color
    }).join(", ") + (ok ? "" : "; expected \"" + c.reads + "\" at " + readablePx + " px or more in " + color)
  }

  Item {
    Repeater {
      id: slots
      model: test.cases
      delegate: Item {
        id: slot
        required property var modelData
        readonly property Item pill: loader.item

        readonly property QtObject service: QtObject {
          property var settings: ({})
          property bool hasHome: true
          property var home: ({ lat: 0, lon: 0 })
          property int nearbyCount: slot.modelData.count
          property real nearbyRadiusNm: 100
          property double nearbyMs: 0
          property double lastUpdateMs: 0
          property var emergencies: slot.modelData.squawk
            ? [{ sq: slot.modelData.squawk, hex: "abc123", cs: "TEST1", lat: 0, lon: 0 }] : []
          property var nearest: []
          property var routes: ({})
          property int worldCount: -1
          property string units: "metric"
          property string status: "ok"
        }
        readonly property QtObject bar: QtObject {
          property var shell: ({ serviceFor: function() { return slot.service } })
          property bool vertical: slot.modelData.vertical === true
          property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
          property string fontFamily: Style.font.family
          property color barForeground: "#c0caf5"
          property color urgent: "#f7768e"
        }
        // An absolute path: Quickshell resolves relative ones inside its config folder only.
        Loader {
          id: loader
          source: "file://" + Quickshell.env("WIDGET")
          onLoaded: item.bar = slot.bar
        }
      }
    }
  }

  Timer {
    interval: 500
    running: true
    onTriggered: {
      var failed = false
      for (var i = 0; i < slots.count; i++) {
        if (!slots.itemAt(i).pill) return Qt.exit(1)
        var result = test.check(slots.itemAt(i))
        console.log("RESULT " + result)
        failed = failed || result.startsWith("FAIL")
      }
      Qt.exit(failed ? 1 : 0)
    }
  }
}
