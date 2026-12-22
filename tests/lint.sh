#!/bin/bash
. /src/tests/lib.sh
ok "chezmoi apply"

if out=$(mango -c "$HOME/.config/mango/config.conf" -p 2>&1) && [ -z "$out" ]; then ok "mango config"; else fail "mango config" "$out"; fi

qs=/tmp/modules/qs
mkdir -p /tmp/modules
cp -r "$shell" $qs
cd $qs || exit 1
find . -type d | while read -r dir; do
  {
    echo "module qs$(echo "${dir#.}" | tr / .)"
    for f in "$dir"/[A-Z]*.qml; do
      [ -e "$f" ] || continue
      grep -q "^pragma Singleton" "$f" && printf "singleton "
      echo "$(basename "$f" .qml) 1.0 $(basename "$f")"
    done
  } > "$dir/qmldir"
done
mapfile -d '' -t qml < <(find . -name '*.qml' -print0)
if "${QMLLINT:-/usr/lib64/qt6/bin/qmllint}" --max-warnings -1 -I /tmp/modules -I /usr/lib64/qt6/qml "${qml[@]}" > /tmp/qmllint 2>&1; then
  # Match known diagnostics, not arbitrary mentions of a type or property.
  cat > /tmp/qmllint-known <<'KNOWN'
^Warning: [^:]+:: Type \w+ not declared as singleton in qmldir but using pragma Singleton \[import\]$
^Warning: [^:]+:[0-9]+:[0-9]+: Member "\w+" not found on type "qs::io::JsonObject" \[missing-property\]$
^Warning: [^:]+:[0-9]+:[0-9]+: Type PanelWindow is not creatable\. \[uncreatable-type\]$
^Warning: bar/(Bar|Popout)\.qml:[0-9]+:[0-9]+: (Id for object (Popout|Rectangle) shadows property "(popout|area)"\. Rename one or the other\.|Note: Id defined here) \[id-shadows-member\]$
^Warning: bar/Popout\.qml:[0-9]+:[0-9]+: Cannot assign binding of type QObject to QQuickItem \[incompatible-type\]$
^Warning: bar/Popout\.qml:[0-9]+:[0-9]+: Type "Margins" of property "margins" not found\. This is likely due to a missing dependency entry or a type not being exposed declaratively\. \[unresolved-type\]$
^Warning: (notifications/NotificationPopup|osd/Osd)\.qml:[0-9]+:[0-9]+: (unknown grouped property scope margins\. \[unqualified\]|Type margins is used but it is not resolved \[unresolved-type\])$
^Warning: (bar/(Popout|Tags)|components/(Menu|MenuRow))\.qml:[0-9]+:[0-9]+: Member "(key|tagId|triggered|keyRow)" not found on type "QQuickItem" \[missing-property\]$
^Warning: components/Frame\.qml:[0-9]+:[0-9]+: Member "devicePixelRatio" not found on type "QObject" \[missing-property\]$
^Warning: polkit/PolkitPrompt\.qml:[0-9]+:[0-9]+: Member "replace" not found on type "QJSPrimitiveValue" \[missing-property\]$
^Warning: services/(Apps|Clipboard|Dmenu|Emoji|Windows)\.qml:[0-9]+:[0-9]+: Expression statement has no obvious effect\. \[confusing-expression-statement\]$
^Warning: services/Dmenu\.qml:[0-9]+:[0-9]+: Member "connected" not found on type (call to method createObject, returning QObject|"QObject") \[missing-property\]$
^Warning: services/(Fingerprint|SystemUsage)\.qml:[0-9]+:[0-9]+: Cannot assign binding of type QVariantMap to QVariantHash \[incompatible-type\]$
^Warning: services/Network\.qml:[0-9]+:[0-9]+: Member "network" not found on type "qs::network::NetworkDevice" \[missing-property\]$
^Warning: services/(Recorder|Screenshot)\.qml:[0-9]+:[0-9]+: Member "formatDateTime" not found on type "Qt" \[missing-property\]$
^Warning: shell\.qml:[0-9]+:[0-9]+: Member "(bar|osd)" not found on type "QObject" \[missing-property\]$
KNOWN
  grep -E '^(Warning|Error):' /tmp/qmllint | grep -Ev -f /tmp/qmllint-known > /tmp/ours
  case $? in
    0) fail "qmllint" "$(cat /tmp/ours)" ;;
    1) ok "qmllint" ;;
    *) fail "qmllint" "could not filter diagnostics" ;;
  esac
else
  fail "qmllint" "$(cat /tmp/qmllint)"
fi

syntax() {
  case "${1##*.}:$(head -n 1 "$1")" in
    py:*|*:*python3*) python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), filename=sys.argv[1])' "$1" ;;
    *:'#!/bin/sh') sh -n "$1" ;;
    *) bash -n "$1" ;;
  esac
}
for f in /src/tests/run /src/tests/*.sh /src/tests/*.py /src/dot_local/bin/* /src/*.sh \
  /src/dot_bashrc /src/dot_bashrc.d/*.bash; do
  if syntax "$f"; then ok "syntax ${f#/src/}"; else fail "syntax ${f#/src/}"; fi
done

while read -r cmd; do
  case $cmd in ''|'#'*) continue ;; esac
  grep -rqwF -- "$cmd" "$HOME/.config" "$HOME/.local" /src/run_onchange_after_settings.sh || fail "commands.txt" "$cmd is listed but unused"
done < /src/tests/commands.txt

# Every program mango starts has to be on the list the os image is checked against, or in this repo.
sed -nE 's/^(bind[a-z]*=[^,]*,[^,]*,spawn,|exec(_once)?=)([^ ]+).*/\3/p' "$HOME/.config/mango/config.conf" | sed 's/^\$qs$/qs/' | sort -u | while read -r cmd; do
  case $cmd in '~/'*) [ -x "$HOME/${cmd#'~/'}" ] || echo "$cmd"; continue ;; esac
  grep -qx -- "$cmd" /src/tests/commands.txt || echo "$cmd"
done > /tmp/unlisted
if [ -s /tmp/unlisted ]; then fail "mango commands listed" "$(tr '\n' ' ' < /tmp/unlisted)"; else ok "mango commands listed"; fi

exit $((fails > 0))
