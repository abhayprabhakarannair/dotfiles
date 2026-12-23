#!/bin/bash
# Runs the shell scripts on their own, with stand-ins for what they start.
. /src/tests/lib.sh
REAL_CHEZMOI=$(command -v chezmoi)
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
check_session() {
  local name=$1 count=$2 pid=$3 expected_runs=${4:-$2} expected_status=${5:-0} status=0
  session "$count" "$pid" || status=$?
  if [ "$status" -eq "$expected_status" ]; then
    check "$name" runs "$expected_runs"
  else
    fail "$name" "qs-session exited $status, expected $expected_status"
  fi
}
check_session "a clean shell exit is final" 1 $$
check_session "a failed shell is started again" 3 $$
true & gone=$!
wait "$gone"
check_session "the shell is not restarted without mango" 3 "$gone" 1 1

# dev-add: checks packages in the box before touching the ini.
unset CONTAINER_ID
. "$HOME/.bashrc.d/dev.bash"
ini=/tmp/distrobox.ini
stub chezmoi "[ \"\$1\" = source-path ] && echo $ini; exit 0"
stub distrobox 'case $1 in
  list) cat /tmp/boxes ;;
  enter) case " $* " in *" missing "*) exit 100 ;; esac; echo "$*" >> /tmp/distrobox.log ;;
  assemble)
    echo "$*" >> /tmp/distrobox.log
    if [ -e /tmp/fail-rebuild ]; then
      : > /tmp/boxes
      exit 1
    fi ;;
esac'
echo 'a259 | dev                  | Up 3 hours' > /tmp/boxes
packages() { grep -qxF "additional_packages=\"$1\"" $ini || { cat $ini; false; }; }
rebuilt() { grep -q "assemble create --replace" /tmp/distrobox.log; }
dev_add() {
  : > /tmp/distrobox.log
  printf '[dev]\nadditional_packages="%s"\n' "curl g++" > $ini
  dev-add "$@" >/tmp/dev-add.log 2>&1
}
if dev_add jq libssl-dev; then
  check "dev-add adds packages" packages "curl g++ jq libssl-dev"
  check "dev-add rebuilds" rebuilt
else
  fail "dev-add adds packages" "$(cat /tmp/dev-add.log)"
fi
if dev_add jq curl jq g++; then
  check "dev-add skips duplicates" packages "curl g++ jq"
else
  fail "dev-add skips duplicates" "$(cat /tmp/dev-add.log)"
fi
dev_add curl && ! rebuilt && ok "dev-add leaves the box alone with nothing new" || fail "dev-add with nothing new"

touch /tmp/fail-rebuild
if dev_add jq; then fail "dev-add reports a failed replacement"; else check "dev-add keeps the desired packages" packages "curl g++ jq"; fi
rm /tmp/fail-rebuild
: > /tmp/distrobox.log
if dev-add jq >/tmp/dev-add.log 2>&1; then
  check "dev-add retries the replacement even when the box is gone" rebuilt
else
  fail "dev-add retries the replacement" "$(cat /tmp/dev-add.log)"
fi
: > /tmp/distrobox.log
dev-add jq >/tmp/dev-add.log 2>&1 && ! rebuilt && ok "successful retry clears the pending rebuild" || fail "successful retry clears the pending rebuild"
echo 'a259 | dev | Up' > /tmp/boxes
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

# The settings script has to fail on incomplete setup, or chezmoi never runs it again.
settings=/src/run_onchange_after_settings.sh
saved_theme() { [ "$(gsettings get org.gnome.desktop.interface cursor-theme)" = "'Bibata-Modern-Classic'" ]; }
export -f saved_theme
if env -u DBUS_SESSION_BUS_ADDRESS sh $settings 2>/dev/null; then fail "settings need a session bus"; else ok "settings need a session bus"; fi
if GSETTINGS_BACKEND=memory dbus-run-session -- sh $settings 2>/dev/null; then fail "unsaved settings are noticed"; else ok "unsaved settings are noticed"; fi
if dbus-run-session -- bash -c "sh $settings && saved_theme" 2>/dev/null; then ok "settings are saved"; else fail "settings are saved"; fi
REAL_GSETTINGS=$(command -v gsettings)
export REAL_GSETTINGS
stub gsettings 'if [ "$1" = set ] && [ "$3" = font-name ]; then exit "${FONT_WRITE_STATUS:?}"; fi
exec "$REAL_GSETTINGS" "$@"'
check_font_failure() {
  local name=$1
  if FONT_WRITE_STATUS=$2 dbus-run-session -- bash -c '
    schema=org.gnome.desktop.interface
    "$REAL_GSETTINGS" set "$schema" cursor-theme Bibata-Modern-Classic &&
      "$REAL_GSETTINGS" set "$schema" font-name "Sans 12" &&
      saved_theme &&
      [ "$("$REAL_GSETTINGS" get "$schema" font-name)" = "$1" ]' bash "'Sans 12'" 2>/dev/null; then
    if FONT_WRITE_STATUS=$2 dbus-run-session -- sh "$settings" 2>/dev/null; then fail "$name"; else ok "$name"; fi
  else
    fail "$name" "could not seed desktop settings"
  fi
}
check_font_failure "a failed font write is noticed with the correct cursor already set" 1
check_font_failure "an unsaved font write is noticed" 0

# cc-mold: asks for mold only where there is one.
stub cc 'echo "$*"'
rm -f /tmp/stub/mold
[ "$("$HOME/.local/bin/cc-mold" -o x)" = "-o x" ] && ok "links without mold" || fail "links without mold"
stub mold ''
[ "$("$HOME/.local/bin/cc-mold" -o x)" = "-fuse-ld=mold -o x" ] && ok "links with mold" || fail "links with mold"

# .chezmoiignore: gates desktop configs and settings.sh on installed tools.
chezmoi_managed_with() {
  PATH="$1" "$REAL_CHEZMOI" --source=/src managed --include=files,scripts
}
bins=/tmp/ignore-bins
rm -rf "$bins" && mkdir -p "$bins"
if out=$(chezmoi_managed_with "$bins") &&
  printf '%s\n' "$out" | grep -qxF "install-mise.sh" &&
  ! printf '%s\n' "$out" | grep -qE '^(settings\.sh|\.config/(ghostty|mango|quickshell|xdg-desktop-portal-termfilechooser|yazi)(/|$)|\.local/(bin/qs-|share/applications/yazi\.desktop$|state/mango(/|$)))'; then
  ok "ignores desktop files and settings.sh without desktop tools"
else
  fail "ignores desktop files and settings.sh without desktop tools" "$out"
fi
touch "$bins/yazi" && chmod +x "$bins/yazi"
if out=$(chezmoi_managed_with "$bins") &&
  printf '%s\n' "$out" | grep -qxF ".config/yazi/theme.toml" &&
  ! printf '%s\n' "$out" | grep -qE '^(settings\.sh|\.config/(ghostty|mango|quickshell|xdg-desktop-portal-termfilechooser)(/|$)|\.local/(bin/qs-|share/applications/yazi\.desktop$|state/mango(/|$)))'; then
  ok "keeps yazi config without ghostty desktop entry"
else
  fail "keeps yazi config without ghostty desktop entry" "$out"
fi
rm -f "$bins/yazi" && touch "$bins/ghostty" && chmod +x "$bins/ghostty"
if out=$(chezmoi_managed_with "$bins") &&
  printf '%s\n' "$out" | grep -qxF ".config/ghostty/config.ghostty" &&
  ! printf '%s\n' "$out" | grep -qE '^(settings\.sh|\.config/(mango|quickshell|xdg-desktop-portal-termfilechooser|yazi)(/|$)|\.local/(bin/qs-|share/applications/yazi\.desktop$|state/mango(/|$)))'; then
  ok "keeps ghostty config without yazi desktop entry"
else
  fail "keeps ghostty config without yazi desktop entry" "$out"
fi
touch "$bins/mango" "$bins/yazi" && chmod +x "$bins/mango" "$bins/yazi"
if out=$(chezmoi_managed_with "$bins") &&
  printf '%s\n' "$out" | grep -qxF "settings.sh" &&
  printf '%s\n' "$out" | grep -qxF ".config/mango/config.conf" &&
  printf '%s\n' "$out" | grep -qxF ".config/quickshell/shell.qml" &&
  printf '%s\n' "$out" | grep -qxF ".config/xdg-desktop-portal-termfilechooser/config" &&
  printf '%s\n' "$out" | grep -qxF ".local/bin/qs-dmenu" &&
  printf '%s\n' "$out" | grep -qxF ".local/bin/qs-session" &&
  printf '%s\n' "$out" | grep -qxF ".local/bin/qs-wallpaper-picker" &&
  printf '%s\n' "$out" | grep -qxF ".config/ghostty/config.ghostty" &&
  printf '%s\n' "$out" | grep -qxF ".config/yazi/theme.toml" &&
  printf '%s\n' "$out" | grep -qxF ".local/share/applications/yazi.desktop"; then
  ok "keeps desktop files and settings.sh with desktop tools"
else
  fail "keeps desktop files and settings.sh with desktop tools" "$out"
fi

exit $((fails > 0))
