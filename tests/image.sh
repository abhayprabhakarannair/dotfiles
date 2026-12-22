#!/bin/bash
# Run against an os image: does it provide everything the desktop config uses?
missing=0
while read -r cmd; do
  case $cmd in ''|'#'*) continue ;; esac
  command -v "$cmd" >/dev/null || { echo "FAIL  missing command: $cmd"; missing=1; }
done < /src/tests/commands.txt
for module in Quickshell Shell/Logind Shell/Search; do
  [ -e "/usr/lib64/qt6/qml/$module/qmldir" ] || { echo "FAIL  missing QML module: $module"; missing=1; }
done
[ -e /usr/share/unicode/emoji/emoji-test.txt ] || { echo "FAIL  missing emoji data"; missing=1; }
[ $missing = 1 ] || echo "ok    image provides everything"
exit $missing
