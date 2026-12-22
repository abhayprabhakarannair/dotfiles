#!/bin/bash
# Test the chooser handoff with the versions installed in the OS image.
set -u
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  exec dbus-run-session -- bash "$0"
fi
. /src/tests/lib.sh

export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 LIBGL_ALWAYS_SOFTWARE=1
mkdir "$HOME/Pictures"
image="$HOME/Pictures/Chosen #1%.ppm"
printf 'P6\n1 1\n255\n\377\000\377' > "$image"
: > /tmp/chooser-sway.conf
sway -c /tmp/chooser-sway.conf > /tmp/chooser-sway.log 2>&1 &
compositor=$!
trap 'kill "$compositor" 2>/dev/null || :' EXIT

wayland_ready() {
  WAYLAND_DISPLAY=$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -type s -name 'wayland-*' -printf '%f' -quit)
  [ -n "$WAYLAND_DISPLAY" ]
}
check "headless Wayland" wayland_ready
[ "$fails" -eq 0 ] || { cat /tmp/chooser-sway.log; exit 1; }
export WAYLAND_DISPLAY

# Sway normally exports this only to programs it starts itself.
SWAYSOCK=$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -type s -name 'sway-ipc.*.sock' -print -quit)
export SWAYSOCK
picker_running() { swaymsg -t get_tree | grep -q '"app_id": "file.picker"'; }
mkdir /tmp/stub
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > /tmp/qs.args\n' > /tmp/stub/qs
chmod +x /tmp/stub/qs
PATH=/tmp/stub:$PATH
valid_choice() { [ "$(cat /tmp/qs.args)" = "$(printf '%s\n' ipc call wallpaper set "$image")" ]; }

timeout 30 "$HOME/.local/bin/qs-wallpaper-picker" "$HOME/Pictures" > /tmp/chooser.log 2>&1 &
picker=$!
check "Ghostty opened the picker window" picker_running
if [ "$fails" -eq 0 ]; then
  wtype -s 1000 -k Return || fail "selecting the image"
  check "the selected path is handed over unchanged" valid_choice
fi
if [ "$fails" -ne 0 ]; then
  kill "$picker" 2>/dev/null || :
fi
wait "$picker" || fail "wallpaper picker exit" "$(cat /tmp/chooser.log)"
exit $((fails > 0))
