#!/bin/sh
# Start the real Service.qml in a real Quickshell (no window, a fake curl and
# Wi-Fi helper, a throwaway HOME) and check that it asks nobody before the user
# chose a location or after they took the choice back, finds the home they
# chose and asks nobody else for it, what it says after a flight search, that a
# late Wi-Fi answer changes nothing, and which source carries the traffic.
#
#   tests/service/run.sh             needs quickshell; about 60 s, no request leaves the machine
#
# The offline cases start with no network, which comes up 3 s later (shell.qml).
# A number instead of "online" is the HTTP status that every host answers with.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
status=0
# A copy, because the service starts the helpers that lie next to it.
cp "$here/../../Service.qml" "$here/../../Model.js" "$here/../../flightline-feed" "$here/bin/flightline-locate" "$tmp"

run() {  # run <case> <online|offline|HTTP status> <result to expect> [weather.json]
  dir=$tmp/$1
  weather=$dir/home/.local/state/omarchy/settings
  mkdir -p "$weather" "$dir/run"
  chmod 700 "$dir/run"
  : > "$dir/curl.log"
  [ -z "${4:-}" ] || printf '%s\n' "$4" > "$weather/weather.json"
  [ "$2" = offline ] || printf '%s' "${2#online}" > "$dir/online"
  # The quota cases: that source answers 429 and asks for 8 h 20 min of rest.
  case $1 in
    feed-open-quota) echo "429 30000" > "$dir/api.adsb.lol" ;;
    cleared-before-answer) touch "$dir/slow-wttr.in" ;;
    flight-quota) echo "429 30000" > "$dir/opendata.adsb.fi" ;;
  esac
  env -i PATH="$here/bin:$PATH" HOME="$dir/home" XDG_RUNTIME_DIR="$dir/run" TEST_DIR="$dir" CASE="$1" \
    SERVICE="$tmp/Service.qml" LC_ALL=C.UTF-8 QT_QPA_PLATFORM=offscreen \
    timeout 40 quickshell -p "$here/shell.qml" > "$dir/out.log" 2>&1 || true
  result=$(sed -n 's/^.*RESULT //p' "$dir/out.log")
  # An offline case proves nothing unless a lookup failed first.
  if [ "$2" = offline ] && [ -n "$result" ] && ! grep -q '^refused' "$dir/curl.log"; then
    result="no lookup was refused while offline"
  fi
  # Nor does a Wi-Fi case whose helper has not answered.
  [ "$1" != cleared-before-answer ] || grep -q 'answered 200 https://wttr.in' "$dir/curl.log" || result="wttr.in was not asked"
  case $1 in wifi*) grep -q '^located' "$dir/curl.log" || result="no answer from the Wi-Fi helper" ;; esac
  # Without a choice nobody is asked for anything. A saved home needs no lookup,
  # also before the widget has handed it over. Only the name of a weather
  # location needs the geocoder, and wttr.in is asked only when the user chose it.
  # The feed asks one source only while that one answers.
  case $1 in
    unchosen*|weather-unset) unasked=https ;;
    cleared-*offline) unasked=answered ;;
    saved-city|weather-coordinates) unasked="wttr.in geocoding" ;;
    *weather-name*) unasked=wttr.in ;;
    online-from-start|offline-then-online) unasked=geocoding ;;
    feed-closed) unasked=api.adsb.lol ;;
    feed-open) unasked=opendata.adsb.fi ;;
    *) unasked= ;;
  esac
  for host in $unasked; do
    if grep -q "$host" "$dir/curl.log"; then result="asked $host, which this case does not need"; fi
  done
  # The home at 5.5123, 6.5987 goes out rounded.
  if [ "$1" = weather-coordinates ] && ! grep -q '/lat/5.51/lon/6.60/' "$dir/curl.log"; then
    result="the feed got another place than 5.51, 6.60"
  fi
  if [ "$1" = weather-name-unknown ] && [ "$(grep -c geocoding "$dir/curl.log")" != 1 ]; then
    result="asked again for a name that nobody knows"
  fi
  case $1 in *-quota)
    [ "$(grep -c 'answered 429' "$dir/curl.log")" = 1 ] || result="asked again before the Retry-After was over" ;;
  esac
  case $result in
    "$3 after "*) echo "ok   $1: $result" ;;
    *)
      echo "FAIL $1: expected $3, got: ${result:-no result}"
      sed 's/^/     /' "$dir/curl.log"
      [ -n "$result" ] || cat "$dir/out.log"
      status=1 ;;
  esac
}

run unchosen online "no home" '{"name": "Town", "latitude": 5.5123, "longitude": 6.5987}'
run online-from-start online "home from ip"
run offline-then-online offline "home from ip"
run offline-then-online-weather-name offline "home from omarchy" '{"name": "Town"}'
run flight-not-flying online "flight notfound"
run flight-offline offline "flight notfound, could not ask"
run flight-rate-limited 429 "flight notfound, could not ask"
run flight-quota online "flight notfound, could not ask"
run airline-unknown 404 "flight notfound"
run airline-outage 503 "flight notfound, could not ask"
run saved-city online "home from manual"
run saved-city-then-ip online "home from ip"
run weather-name online "home from omarchy" '{"name": "Town"}'
run weather-name-unknown online "no home" '{"name": "Nowhere"}'
run weather-coordinates online "home from omarchy" '{"name": "Town", "latitude": 5.5123, "longitude": 6.5987}'
run weather-unset online "no home"
run cleared-while-offline offline "no home"
run cleared-weather-while-offline offline "no home" '{"name": "Town"}'
run cleared-home online "no home, nothing to ask"
run cleared-home-ip online "no home, nothing to ask"
run cleared-home-weather online "no home, nothing to ask" '{"name": "Town"}'
run cleared-before-answer online "no home, nothing to ask"
run wifi online "home from wifi"
run wifi-then-city online "home from manual"
run wifi-then-cancel online "home from ip"
run wifi-then-cancel-then-wifi online "home from wifi"
run feed-closed online "feed from adsb.fi"
run feed-closed-adsb.lol online "feed from adsb.lol"
run feed-open online "feed from adsb.lol"
run feed-open-adsb.fi online "feed from adsb.fi"
run feed-open-quota online "feed from adsb.fi"
exit $status
