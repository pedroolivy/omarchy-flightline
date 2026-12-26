import QtQuick
import Quickshell
import Quickshell.Io

// One case of tests/service/run.sh: load the service, bring the network up,
// report how the flight search ended or the first home it finds (or that it
// found none) and quit. A Wi-Fi case reports the home it ends up with, a feed
// case the source of the first traffic.
ShellRoot {
  id: test

  // After the service's own startup retry (1.5 s) and before its first
  // backed-off one (5 s at the earliest).
  readonly property int onlineAfterMs: 3000
  // Past the second backed-off retry, which comes 17.3 s in at the latest.
  readonly property int deadlineMs: 20000
  // The fake Wi-Fi helper answers after half a second.
  readonly property int wifiSettledMs: 2000

  readonly property string name: Quickshell.env("CASE")
  // A feed case saves this home, next to a setting that only an older version
  // knew: feed-<closed|open>[-<the feedSource setting>]. In feed-open-quota
  // adsb.lol has no requests left, which must not show while adsb.fi works.
  readonly property var feedCase: /^feed-(closed|open)-?(.*)$/.exec(name)
  readonly property var city: ({ homeName: "City", homeLat: 5.5, homeLon: 6.5, homeSource: "manual" })
  property bool errorShown: false
  property double startMs: 0

  function report(text) {
    console.log("RESULT " + text + " after " + ((Date.now() - startMs) / 1000).toFixed(1) + " s")
    Qt.quit()
  }

  // An absolute path: Quickshell resolves relative ones inside its config folder only.
  Loader {
    id: service
    source: "file://" + Quickshell.env("SERVICE")
    onLoaded: {
      test.startMs = Date.now()
      // The bar widget hands over its shell.json entry. In the shell it loads after the service.
      if (test.name === "saved-city") widgetLoads.start()
      else if (test.feedCase) {
        if (test.feedCase[1] === "open") {
          item.setPanelOpen(test, true)
          item.setView(5.5, 6.5, 5000)
        }
        item.settings = Object.assign({ wideQueries: "false", feedSource: test.feedCase[2].replace("quota", "") }, test.city)
      } else item.settings = ({})
      // The search comes once the closed bar's own request was refused.
      if (test.name === "flight-quota") item.settings = test.city
      else if (test.name.startsWith("flight-")) item.findFlight("TAM3054")
      // Only adsbdb can turn this airline into a callsign prefix.
      else if (test.name.startsWith("airline-")) item.findFlight("ZZ 3054")
      else if (test.name.startsWith("wifi")) {
        // All in one go, so the helper always answers after the last click.
        item.locateWithWifi()
        if (test.name === "wifi-then-city") item.saveHome("City", 5.5, 6.5, "manual", 0)
        if (test.name.startsWith("wifi-then-cancel")) item.cancelLocate()
        if (test.name === "wifi-then-cancel-then-wifi") secondPress.start()
      }
    }
  }

  Timer {
    id: widgetLoads
    interval: 300
    onTriggered: service.item.settings = test.city
  }

  // Pressed again while the cancelled lookup still runs.
  Timer {
    id: secondPress
    interval: 200
    onTriggered: service.item.locateWithWifi()
  }

  Process {
    id: networkUp
    command: ["touch", Quickshell.env("TEST_DIR") + "/online"]
  }
  Timer {
    interval: test.onlineAfterMs
    running: true
    onTriggered: networkUp.running = true
  }

  Timer {
    interval: 100
    repeat: true
    running: true
    onTriggered: {
      var s = service.item
      if (!s) Qt.quit()
      else if (test.name.startsWith("wifi") && Date.now() - test.startMs < test.wifiSettledMs) return
      else if (test.feedCase && Date.now() - test.startMs < test.deadlineMs) {
        test.errorShown = test.errorShown || s.status === "error"
        if (s.trafficRev > 0) test.report("feed from " + s.activeSource + (test.errorShown ? ", error shown" : ""))
      } else if (test.name === "flight-quota" && !s.flightStatus && Date.now() - test.startMs < test.deadlineMs) {
        if (s.sourceHealth["adsb.fi"].failures > 0) s.findFlight("TAM3054")
      } else if (s.flightStatus) {
        if (s.flightStatus !== "searching") test.report("flight " + s.flightStatus + (s.flightError ? ", could not ask" : ""))
      } else if (s.hasHome) test.report("home from " + s.home.source)
      else if (Date.now() - test.startMs >= test.deadlineMs) test.report("no home")
    }
  }
}
