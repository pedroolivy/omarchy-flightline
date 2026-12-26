#!/bin/sh
# Draw the real BarWidget.qml with the installed Omarchy shell's own components
# in Quickshell (no window, a fake bar and service, a throwaway HOME) and check
# that the pill can be read.
#
#   tests/shell/run.sh               needs quickshell and Omarchy, skips without them; about 1 s
#   OMARCHY_PATH=dir tests/shell/run.sh        another Omarchy, such as an unpacked older package
#
# Panel.qml needs layer shell, which offscreen has not: the pill draws without it.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
command -v quickshell > /dev/null || { echo "skip: quickshell is not installed"; exit 0; }
[ -d "$omarchy/shell" ] || { echo "skip: no Omarchy shell in $omarchy/shell"; exit 0; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

# qs.Commons and qs.Ui are looked up next to shell.qml.
mkdir -p "$tmp/config" "$tmp/home" "$tmp/run"
chmod 700 "$tmp/run"
cp "$here/shell.qml" "$tmp/config/"
ln -s "$omarchy/shell/Commons" "$omarchy/shell/Ui" "$tmp/config/"

status=0
env -i PATH="$PATH" HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" OMARCHY_PATH="$omarchy" \
  WIDGET="$here/../../BarWidget.qml" LC_ALL=C.UTF-8 QT_QPA_PLATFORM=offscreen \
  timeout 20 quickshell -p "$tmp/config" > "$tmp/out.log" 2>&1 || status=1
sed -n 's/^.*RESULT //p' "$tmp/out.log"
# No result: the widget or the test did not load, and the log says why.
grep -q 'RESULT ' "$tmp/out.log" || { cat "$tmp/out.log"; status=1; }
exit $status
