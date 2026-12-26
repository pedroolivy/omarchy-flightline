import QtQuick
import Quickshell
import Quickshell.Io

// One case of tests/service/run.sh: load the service, bring the network up,
// report how the flight search ended or the first home it finds (or that it
// found none) and quit.
ShellRoot {
  id: test

  // After the service's own startup retry (1.5 s) and before its first
  // backed-off one (5 s at the earliest).
  readonly property int onlineAfterMs: 3000
  // Past the second backed-off retry, which comes 17.3 s in at the latest.
  readonly property int deadlineMs: 20000

  readonly property string name: Quickshell.env("CASE")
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
      if (test.name.startsWith("flight-")) item.findFlight("TAM3054")
      // Only adsbdb can turn this airline into a callsign prefix.
      else if (test.name.startsWith("airline-")) item.findFlight("ZZ 3054")
    }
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
      else if (s.flightStatus) {
        if (s.flightStatus !== "searching") test.report("flight " + s.flightStatus + (s.flightError ? ", could not ask" : ""))
      } else if (s.hasHome) test.report("home from " + s.home.source)
      else if (Date.now() - test.startMs >= test.deadlineMs) test.report("no home")
    }
  }
}
