import QtQuick
import Quickshell
import Quickshell.Io

// One case of tests/service/run.sh: load the service, bring the network up,
// report how the flight search ended or the first home it finds (or that it
// found none) and quit. A Wi-Fi case and one that expects no home report what
// they end up with, a feed case the source of the first traffic.
ShellRoot {
  id: test

  // After the service's own startup retry (1.5 s) and before its first
  // backed-off one (5 s at the earliest).
  readonly property int onlineAfterMs: 3000
  // Past the second backed-off retry, which comes 17.3 s in at the latest.
  readonly property int deadlineMs: 20000
  // When a case has settled: the fake Wi-Fi helper answers after half a second,
  // the startup retry comes after 1.5 s, and a lookup that failed offline is
  // tried again 5.8 s in at the latest.
  readonly property int settledMs: name.endsWith("-while-offline") ? 8000 : /^(unchosen|weather-|cleared-before)/.test(name) ? 3000
    : name.startsWith("wifi") ? 2000 : 0

  readonly property string name: Quickshell.env("CASE")
  // A feed case saves this home, next to a setting that only an older version
  // knew: feed-<closed|open>[-<the feedSource setting>]. In feed-open-quota
  // adsb.lol has no requests left, which must not show while adsb.fi works.
  readonly property var feedCase: /^feed-(closed|open)-?(.*)$/.exec(name)
  readonly property var city: ({ homeName: "City", homeLat: 5.5, homeLon: 6.5, homeSource: "manual" })
  // What the user chose. The unchosen case is an entry from a version that
  // followed the weather location without asking.
  readonly property var chosen: name === "unchosen" ? { wideQueries: "false" }
    : { homeSource: name.includes("weather") ? "omarchy" : "ip" }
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
      } else item.settings = test.chosen
      if (test.name === "saved-city-then-ip") {
        item.settings = test.city
        item.followSource("ip")
      }
      if (test.name === "cleared-home") {
        item.settings = test.city
      }
      if (test.name.startsWith("cleared-home")) {
        item.setPanelOpen(test, true)
        item.setView(5.5, 6.5, 100)
      }
      if (test.name === "cleared-before-answer") takenBack.start()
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

  // While wttr.in is still thinking.
  Timer {
    id: takenBack
    interval: 500
    onTriggered: service.item.clearHome()
  }

  // After the first lookup was refused, before the network is there.
  Timer {
    interval: 1000
    running: test.name.endsWith("-while-offline")
    onTriggered: service.item.clearHome()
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
      else if (Date.now() - test.startMs < test.settledMs) return
      else if (test.name.startsWith("cleared-") && !test.name.endsWith("-while-offline")) {
        if (test.name !== "cleared-before-answer" && !(s.trafficRev > 0 && s.hasHome)) return
        s.clearHome()
        var asks = s.planNow() !== null           // with the panel still open
        s.setPanelOpen(test, false)
        asks = asks || s.planNow() !== null
        test.report((s.hasHome ? "home from " + s.home.source : "no home") + (asks ? "" : ", nothing to ask"))
      }
      else if (test.feedCase && Date.now() - test.startMs < test.deadlineMs) {
        test.errorShown = test.errorShown || s.status === "error"
        if (s.trafficRev > 0) test.report("feed from " + s.activeSource + (test.errorShown ? ", error shown" : ""))
      } else if (test.name === "flight-quota" && !s.flightStatus && Date.now() - test.startMs < test.deadlineMs) {
        if (s.sourceHealth["adsb.fi"].failures > 0) s.findFlight("TAM3054")
      } else if (s.flightStatus) {
        if (s.flightStatus !== "searching") test.report("flight " + s.flightStatus + (s.flightError ? ", could not ask" : ""))
      } else if (s.hasHome) test.report("home from " + s.home.source)
      else if (test.settledMs > 0 || Date.now() - test.startMs >= test.deadlineMs) test.report("no home")
    }
  }
}
