#!/bin/bash
# Run against an os image: does it provide everything the desktop config uses?
missing=0
while read -r cmd; do
  case $cmd in ''|'#'*) continue ;; esac
  command -v "$cmd" >/dev/null || { echo "FAIL  missing command: $cmd"; missing=1; }
done < /src/tests/commands.txt
for module in Quickshell; do
  [ -e "/usr/lib64/qt6/qml/$module/qmldir" ] || { echo "FAIL  missing QML module: $module"; missing=1; }
done
for file in /usr/share/unicode/emoji/emoji-test.txt /usr/share/tesseract/tessdata/eng.traineddata \
  /usr/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh; do
  [ -e "$file" ] || { echo "FAIL  missing file: $file"; missing=1; }
done
[ $missing = 1 ] || echo "ok    image provides everything"
exit $missing
