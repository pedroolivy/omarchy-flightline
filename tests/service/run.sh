#!/bin/sh
# Start the real Service.qml in a real Quickshell (no window, a fake curl, a
# throwaway HOME) and check that it finds a home location.
#
#   tests/service/run.sh             needs quickshell; about 15 s, no request leaves the machine
#
# The offline cases start with no network, which comes up 3 s later (shell.qml).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
status=0

run() {  # run <case> <online|offline at the start> <home source to expect> [weather.json]
  dir=$tmp/$1
  weather=$dir/home/.local/state/omarchy/settings
  mkdir -p "$weather" "$dir/run"
  chmod 700 "$dir/run"
  : > "$dir/curl.log"
  [ -z "${4:-}" ] || printf '%s\n' "$4" > "$weather/weather.json"
  [ "$2" = offline ] || : > "$dir/online"
  env -i PATH="$here/bin:$PATH" HOME="$dir/home" XDG_RUNTIME_DIR="$dir/run" TEST_DIR="$dir" \
    SERVICE="$here/../../Service.qml" LC_ALL=C.UTF-8 QT_QPA_PLATFORM=offscreen \
    timeout 40 quickshell -p "$here/shell.qml" > "$dir/out.log" 2>&1 || true
  result=$(sed -n 's/^.*RESULT //p' "$dir/out.log")
  # An offline case proves nothing unless a lookup failed first.
  if [ "$2" = offline ] && [ -n "$result" ] && ! grep -q '^refused' "$dir/curl.log"; then
    result="no lookup was refused while offline"
  fi
  case $result in
    "home from $3 after "*) echo "ok   $1: $result" ;;
    *)
      echo "FAIL $1: expected a home from $3, got: ${result:-no result}"
      sed 's/^/     /' "$dir/curl.log"
      [ -n "$result" ] || cat "$dir/out.log"
      status=1 ;;
  esac
}

run online-from-start online ip
run offline-then-online offline ip
run offline-then-online-weather-name offline omarchy '{"name": "Town"}'
exit $status
