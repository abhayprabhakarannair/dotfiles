#!/bin/bash
. /src/tests/lib.sh
ok "chezmoi apply"

if out=$(mango -c "$HOME/.config/mango/config.conf" -p 2>&1) && [ -z "$out" ]; then ok "mango config"; else fail "mango config" "$out"; fi

for f in /src/tests/run /src/tests/*.sh /src/dot_local/bin/* /src/*.sh; do
  if bash -n "$f"; then ok "syntax ${f#/src/}"; else fail "syntax ${f#/src/}"; fi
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
