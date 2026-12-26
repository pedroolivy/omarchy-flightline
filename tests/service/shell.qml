import QtQuick
import Quickshell
import Quickshell.Io

// One case of tests/service/run.sh: load the service, bring the network up,
// report the first home it finds (or that it found none) and quit.
ShellRoot {
  id: test

  // After the service's own startup retry (1.5 s) and before its first
  // backed-off one (5 s at the earliest).
  readonly property int onlineAfterMs: 3000
  // Past the second backed-off retry, which comes 17.3 s in at the latest.
  readonly property int deadlineMs: 20000

  property double startMs: 0

  function report(text) {
    console.log("RESULT " + text + " after " + ((Date.now() - startMs) / 1000).toFixed(1) + " s")
    Qt.quit()
  }

  // An absolute path: Quickshell resolves relative ones inside its config folder only.
  Loader {
    id: service
    source: "file://" + Quickshell.env("SERVICE")
    onLoaded: test.startMs = Date.now()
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
      if (!service.item) Qt.quit()
      else if (service.item.hasHome) test.report("home from " + service.item.home.source)
      else if (Date.now() - test.startMs >= test.deadlineMs) test.report("no home")
    }
  }
}
