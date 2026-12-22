#!/bin/bash
. /src/tests/lib.sh
ok "chezmoi apply"

if out=$(mango -c "$HOME/.config/mango/config.conf" -p 2>&1) && [ -z "$out" ]; then ok "mango config"; else fail "mango config" "$out"; fi

# Quickshell's own types confuse qmllint in a few known ways; anything else is ours.
known="qs::io::JsonObject|PanelWindow is not creatable|[mM]argins|QQuickItem|QObject|formatDateTime|QJSPrimitiveValue|QVariantHash|NetworkDevice|not declared as singleton|confusing-expression|id-shadows-member"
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
/usr/lib64/qt6/bin/qmllint -I /tmp/modules -I /usr/lib64/qt6/qml $(find . -name "*.qml") > /tmp/qmllint 2>&1
grep -E "^(Warning|Error)" /tmp/qmllint | grep -vE "$known" > /tmp/ours
if [ ! -s /tmp/qmllint ]; then fail "qmllint" "printed nothing"; elif [ -s /tmp/ours ]; then fail "qmllint" "$(cat /tmp/ours)"; else ok "qmllint"; fi

syntax() {
  case "$(head -n 1 "$1")" in
    *python3*) python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), filename=sys.argv[1])' "$1" ;;
    *) bash -n "$1" ;;
  esac
}
for f in /src/tests/run /src/tests/*.sh /src/dot_local/bin/* /src/*.sh; do
  if syntax "$f"; then ok "syntax ${f#/src/}"; else fail "syntax ${f#/src/}"; fi
done

while read -r cmd; do
  case $cmd in ''|'#'*) continue ;; esac
  grep -rqwF -- "$cmd" "$HOME/.config" "$HOME/.local" /src/run_onchange_after_desktop.sh || fail "commands.txt" "$cmd is listed but unused"
done < /src/tests/commands.txt

# Every program mango starts has to be on the list the os image is checked against.
sed -nE 's/^(bind[a-z]*=[^,]*,[^,]*,spawn,|exec(_once)?=)([^ ]+).*/\3/p' "$HOME/.config/mango/config.conf" | sed 's/^\$qs$/qs/' | sort -u | while read -r cmd; do
  grep -qx -- "$cmd" /src/tests/commands.txt || echo "$cmd"
done > /tmp/unlisted
if [ -s /tmp/unlisted ]; then fail "mango commands listed" "$(tr '\n' ' ' < /tmp/unlisted)"; else ok "mango commands listed"; fi

exit $((fails > 0))
