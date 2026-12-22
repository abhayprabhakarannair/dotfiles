#!/bin/bash
# Runs the shell scripts on their own, with stand-ins for what they start.
. /src/tests/lib.sh
mkdir -p /tmp/stub
stub() { printf "#!/bin/sh\n%s\n" "$2" > "/tmp/stub/$1"; chmod +x "/tmp/stub/$1"; }
PATH=/tmp/stub:$PATH

# qs-session: the stand-in fails until the run named in /tmp/qs-ok.
stub qs 'echo run >> /tmp/qs-runs; [ "$(wc -l < /tmp/qs-runs)" -ge "$(cat /tmp/qs-ok)" ]'
session() {
  rm -f /tmp/qs-runs
  echo "$1" > /tmp/qs-ok
  MANGO_INSTANCE_SIGNATURE=/tmp/run/mango-$2.sock timeout 10 "$HOME/.local/bin/qs-session"
}
runs() { [ "$(wc -l < /tmp/qs-runs)" -eq "$1" ]; }
session 1 $$ && check "a clean shell exit is final" runs 1
session 3 $$ && check "a failed shell is started again" runs 3
true & gone=$!
wait "$gone"
session 3 "$gone"
check "the shell is not restarted without mango" runs 1

# dev-add: checks packages in the box before touching the ini.
unset CONTAINER_ID
. "$HOME/.bashrc.d/dev.bash"
ini=/tmp/distrobox.ini
stub chezmoi "[ \"\$1\" = source-path ] && echo $ini; exit 0"
stub distrobox 'case $1 in
  list) cat /tmp/boxes ;;
  enter) case " $* " in *" missing "*) exit 100 ;; esac; echo "$*" >> /tmp/distrobox.log ;;
  assemble) echo "$*" >> /tmp/distrobox.log ;;
esac'
echo 'a259 | dev                  | Up 3 hours' > /tmp/boxes
packages() { grep -qxF "additional_packages=\"$1\"" $ini || { cat $ini; false; }; }
rebuilt() { grep -q "assemble create --replace" /tmp/distrobox.log; }
dev_add() {
  : > /tmp/distrobox.log
  printf '[dev]\nadditional_packages="%s"\n' "curl g++" > $ini
  dev-add "$@" >/tmp/dev-add.log 2>&1
}
dev_add jq libssl-dev && check "dev-add adds packages" packages "curl g++ jq libssl-dev" && check "dev-add rebuilds" rebuilt
dev_add jq curl jq g++ && check "dev-add skips duplicates" packages "curl g++ jq"
dev_add curl && ! rebuilt && ok "dev-add leaves the box alone with nothing new" || fail "dev-add with nothing new"
refused() {
  local name=$1
  shift
  if dev_add "$@" || rebuilt; then fail "$name"; else check "$name" packages "curl g++"; fi
}
refused "dev-add refuses an unknown package" jq missing
refused "dev-add refuses sed characters" 'a/b&c'
refused "dev-add refuses apt's removal suffix" curl-
refused "dev-add refuses a flag" --help
: > /tmp/boxes
refused "dev-add needs a box to check in" jq
echo 'a259 | dev | Up' > /tmp/boxes
echo "additional_packages='curl'" > $ini
if dev-add jq >/dev/null 2>&1; then fail "dev-add with an ini it can't read"; else ok "dev-add refuses an ini it can't read"; fi

# The settings script has to fail when nothing was saved, or chezmoi never runs it again.
settings=/src/run_onchange_after_settings.sh
saved_theme() { [ "$(gsettings get org.gnome.desktop.interface cursor-theme)" = "'Bibata-Modern-Classic'" ]; }
export -f saved_theme
if env -u DBUS_SESSION_BUS_ADDRESS sh $settings 2>/dev/null; then fail "settings need a session bus"; else ok "settings need a session bus"; fi
if GSETTINGS_BACKEND=memory dbus-run-session -- sh $settings 2>/dev/null; then fail "unsaved settings are noticed"; else ok "unsaved settings are noticed"; fi
if dbus-run-session -- bash -c "sh $settings && saved_theme" 2>/dev/null; then ok "settings are saved"; else fail "settings are saved"; fi

# cc-mold: asks for mold only where there is one.
stub cc 'echo "$*"'
rm -f /tmp/stub/mold
[ "$("$HOME/.local/bin/cc-mold" -o x)" = "-o x" ] && ok "links without mold" || fail "links without mold"
stub mold ''
[ "$("$HOME/.local/bin/cc-mold" -o x)" = "-fuse-ld=mold -o x" ] && ok "links with mold" || fail "links with mold"

exit $((fails > 0))
