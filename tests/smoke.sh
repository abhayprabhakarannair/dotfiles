#!/bin/bash
# Starts the real shell in a headless session and uses it like a person would.
if [ -z "$IN_SESSION" ]; then
  # tests/Containerfile omits ghostty and yazi; stub them so chezmoi applies yazi.desktop.
  mkdir -p /tmp/stub
  touch /tmp/stub/ghostty /tmp/stub/yazi && chmod +x /tmp/stub/ghostty /tmp/stub/yazi
  PATH=/tmp/stub:$PATH
  . /src/tests/lib.sh
  echo root:letmein | chpasswd
  sed -i '/^exec_once=/d' "$HOME/.config/mango/config.conf"
  export IN_SESSION=1 WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 QT_QUICK_BACKEND=software
  if [ -e /dev/dri/renderD128 ]; then
    export COMPOSITOR=mango WLR_RENDER_DRM_DEVICE=/dev/dri/renderD128
    dbus-run-session -- mango -s "bash $0 > /tmp/session.log 2>&1; echo done > /tmp/done" > /tmp/compositor.log 2>&1 &
  else
    export COMPOSITOR=sway WLR_RENDERER=pixman MANGO_INSTANCE_SIGNATURE=/tmp/mango.sock
    python3 /src/tests/fake-mango.py /tmp/mango.sock /tmp/mango.log &
    echo "exec 'bash $0 > /tmp/session.log 2>&1; echo done > /tmp/done'" > /tmp/sway.conf
    dbus-run-session -- sway -c /tmp/sway.conf > /tmp/compositor.log 2>&1 &
  fi
  compositor=$!
  for _ in $(seq 180); do
    [ -e /tmp/done ] || ! kill -0 $compositor 2>/dev/null && break
    sleep 1
  done
  echo "compositor: $COMPOSITOR"
  cat /tmp/session.log
  if grep -q "^smoke: 0 failed" /tmp/session.log; then
    if [ "$COMPOSITOR" = sway ]; then grep -qx "dispatch quit" /tmp/mango.log; else ! pgrep -x mango >/dev/null; fi \
      && { ok "log out"; exit 0; }
    fail "log out"
  fi
  echo "--- compositor"; grep -vE "xkbcomp|^>|XKEYBOARD" /tmp/compositor.log | tail -8
  echo "--- shell"; grep -vE "wl_keyboard.leave|File does not exist|pam.subprocess" /tmp/shell.log | tail -15
  exit 1
fi

eval "$(sed '/^chezmoi apply/d' /src/tests/lib.sh)"

# Tools that wait for a mouse or draw their own window are replaced by stand-ins.
mkdir -p /tmp/stub
stub() { printf "#!/bin/sh\n%s\n" "$2" > "/tmp/stub/$1"; chmod +x "/tmp/stub/$1"; }
stub slurp 'case "$(cat /tmp/slurp-mode 2>/dev/null)" in
    cancel) echo "selection cancelled" >&2; exit 1 ;;
    fail) printf "%s\n" "Wayland protocol error" "selection cancelled" >&2; exit 1 ;;
esac
cat /tmp/region'
stub satty 'while [ "$1" != --output-filename ]; do [ "$#" -gt 0 ] || exit 1; shift; done; cat > "$2" && printf "%s\n" "$2" > /tmp/satty.path'
stub ghostty 'printf "%s\n" "$@" > /tmp/ghostty.args
while [ "$#" -gt 0 ]; do
    if [ "$1" = -e ] && [ "$2" = yazi ] && [ "$3" = --chooser-file ]; then shift; exec "$@"; fi
    shift
done'
stub yazi '[ "$1" = --chooser-file ] || exit 1
touch /tmp/wallpaper-picker-started
while [ -e /tmp/hold-wallpaper-picker ]; do sleep 0.1; done
if [ -f /tmp/wallpaper-choice ]; then cat /tmp/wallpaper-choice > "$2"; fi'
stub hyprpicker "printf \"#9c9c9a\" | wl-copy; echo \"#9c9c9a\""
stub wf-recorder 'printf "%s\n" "$*" > /tmp/recorder.args
for file do :; done
printf "recorded\n" > "$file"
exec python3 -c "import signal; signal.signal(2, lambda *_: exit()); signal.pause()"'
echo "0,0 400x40" > /tmp/region
stub systemctl "echo \"\$*\" >> /tmp/systemctl.args"
REAL_NOTIFY_SEND=$(command -v notify-send)
export REAL_NOTIFY_SEND
stub notify-send 'printf "%s|%s\n" "$4" "$5" >> /tmp/notifications
if [ "$4" = "Recording failed" ]; then printf "%s\n" "$5" >> /tmp/recording-errors; fi
exec "$REAL_NOTIFY_SEND" "$@"'
PATH=/tmp/stub:$PATH

export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
python3 /src/tests/fake-logind.py /tmp/logind.log &
logind() { busctl --system call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$@"; }
holds_sleep() { [ "$(grep -E "^(inhibit|released)" /tmp/logind.log | tail -1)" = "$1" ] || { cat /tmp/logind.log; false; }; }
hint() { [ "$(grep "^hint" /tmp/logind.log | tail -1)" = "hint $1" ] || { cat /tmp/logind.log; false; }; }
check "logind stand-in" busctl --system status org.freedesktop.login1

export XDG_STATE_HOME=$HOME/custom-state
qs -p "$shell" > /tmp/shell.log 2>&1 &
shell_pid=$!
wtype -s 600000 & # keeps the seat's keyboard alive between the short wtype calls
ipc() { qs -p "$shell" ipc call "$@"; }
state() { ipc shell status | python3 -c "import json,sys; s=json.load(sys.stdin); sys.exit(0 if ($1) else str($1) + ' ' + json.dumps(s)[:600])"; }
# The keyboard needs a moment to get focus before the first key.
type_in() { wtype -s 700 "$1" -s 500; }
enter() { wtype -s 300 -k Return -s 300; }
clip() { [ "$(wl-paste -n 2>&1)" = "$1" ] || { wl-paste; false; }; }
notified() { [ "$(grep -cF -- "$1" /tmp/notifications)" -eq "$2" ] || { cat /tmp/notifications; false; }; }
shot() { sleep 0.5; grim "/out/$1.png"; }
setting() { [ "$(gsettings get org.gnome.desktop.interface "$1")" = "'$2'" ]; }
pixel() { grim -g "$1 1x1" -t ppm - | tail -c 3 | od -An -tx1 | tr -d ' \n'; }
wallpaper_color() { [ "$(pixel '5,250')" = "$1" ]; }

check "shell starts" state "s['bar']['visible']"
check "mango state" state "s['mango']['tagCount'] == 9 and s['mango']['focused'] == 'HEADLESS-1'"
check "mango layouts" state "'scroller' in s['mango']['layouts']"
check "bar content fits" state "s['bar']['contentFits']"

tag_is() { state "[t['id'] for t in s['mango']['monitors'][0]['tags'] if t['active']] == [$1]"; }
mango_says() { python3 -c 'import os, socket, sys
s = socket.socket(socket.AF_UNIX)
s.connect(os.environ["MANGO_INSTANCE_SIGNATURE"])
s.sendall((sys.argv[1] + "\n").encode())
print(s.makefile().readline())' "$1"; }
mango_says "dispatch view,2" >/dev/null
check "tags follow mango" tag_is 2
if [ "$COMPOSITOR" = sway ]; then
  mango_says "test drop" >/dev/null
  mango_says "dispatch view,3" >/dev/null
  check "tags follow mango after a dropped connection" tag_is 3
fi
mango_says "dispatch view,1" >/dev/null
check "tags follow mango back" tag_is 1

# Exercise the popout's parser in Qt's JS engine rather than Node.
cp -r "$shell" /tmp/process-probe
cat >/tmp/process-probe/probe.qml <<'QML'
import QtQuick
import Quickshell
import qs.bar
import qs.components
import qs.services

ShellRoot {
    ProcessList {}
    MenuRow {
        id: row
        Component.onCompleted: console.info("confirmed", row.confirmed(), row.confirmed(), row.confirmed());
    }
    Connections {
        target: SystemUsage
        function onProcessesChanged() {
            if (SystemUsage.processes.length > 0)
                console.info("process sample received");
        }
    }
}
QML
qs -p /tmp/process-probe/probe.qml > /tmp/process-probe.log 2>&1 &
probe_pid=$!
check "process popout samples in Qt" grep -q "process sample received" /tmp/process-probe.log
check "forgetting takes two requests" grep -q "confirmed false true false" /tmp/process-probe.log
kill "$probe_pid" 2>/dev/null
wait "$probe_pid" 2>/dev/null

# The window launcher has to find windows opened and renamed before and while it is open.
cat >/tmp/process-probe/windows.qml <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    FloatingWindow { id: first; title: "alpha probe" }
    FloatingWindow { title: "beta probe" }
    IpcHandler {
        target: "probe"
        function rename(title: string): void { first.title = title; }
        function active(): string { return ToplevelManager.activeToplevel?.title ?? ""; }
    }
}
QML
qs -p /tmp/process-probe/windows.qml > /tmp/windows-probe.log 2>&1 &
probe_pid=$!
probe() { qs -p /tmp/process-probe/windows.qml ipc call probe "$@"; }
active_window() { probe active | grep -qx "$1"; }
check "probe windows open" active_window ".* probe"
ipc launcher windows
type_in "beta"
enter
check "window launcher focuses a window" active_window "beta probe"
ipc launcher windows
sleep 0.5
probe rename "gamma probe"
type_in "gamma"
enter
check "window launcher follows a rename while open" active_window "gamma probe"
probe rename "delta probe"
ipc launcher windows
type_in "beta"
enter
check "window launcher switches back" active_window "beta probe"
ipc launcher windows
type_in "delta"
enter
check "window launcher knows a rename from while it was closed" active_window "delta probe"
kill "$probe_pid" 2>/dev/null
wait "$probe_pid" 2>/dev/null
shot bar-dark
ipc bar controls
check "controls open" state "s['bar']['popout']['open']"
sleep 1
shot controls-dark
ipc bar controls
check "controls close" state "not s['bar']['popout']['open']"

ipc shell toggleTheme
check "light mode" setting color-scheme prefer-light
check "light gtk theme" setting gtk-theme adw-gtk3
check "light mango colours" cmp "$HOME/.local/state/mango/theme.conf" "$HOME/.config/mango/themes/light.conf"
ipc launcher toggle
shot launcher-light
ipc launcher hide
ipc shell toggleTheme
check "dark mode" setting color-scheme prefer-dark
check "dark mango colours" cmp "$HOME/.local/state/mango/theme.conf" "$HOME/.config/mango/themes/dark.conf"

mkdir "$HOME/Directory with spaces"
gio launch "$HOME/.local/share/applications/yazi.desktop" "file://$HOME/Directory%20with%20spaces"
check "Yazi opens a local path" grep -Fx "$HOME/Directory with spaces" /tmp/ghostty.args

background=$(pixel '5,250')
printf 'P6\n1 1\n255\n\377\000\377' >/tmp/wallpaper.ppm
ipc wallpaper set /tmp/wallpaper.ppm
check "wallpaper displays" wallpaper_color ff00ff
ipc wallpaper set ""
check "clearing wallpaper restores the background" wallpaper_color "$background"
ipc wallpaper set /tmp/wallpaper.ppm
check "wallpaper displays again after clearing" wallpaper_color ff00ff
ipc wallpaper set ""
check "background restored again" wallpaper_color "$background"

notify-send "hello" "from the test"
check "notification popup" state "s['notifications']['popups'] == ['hello']"
notify-send -u critical "Battery critical" "8% left"
check "critical notification" state "'Battery critical' in s['notifications']['popups']"
shot notification

ipc launcher calc
type_in "6*7"
shot calculator
enter
check "calculator copies" clip 42

ipc launcher emoji
type_in "rocket"
enter
check "emoji copies" clip 🚀

printf 'first entry' | cliphist store
printf 'second entry' | cliphist store
ipc launcher clipboard
type_in "first"
shot clipboard
enter
check "clipboard history copies" clip "first entry"

printf 'alpha\nbeta\n' | "$HOME/.local/bin/qs-dmenu" -p pick > /tmp/dmenu &
type_in "bet"
enter
check "qs-dmenu answers" grep -qx beta /tmp/dmenu

# Mark completion of the IPC handoff before reloading or terminating the shell.
mkdir /tmp/dmenu-test
cat >/tmp/dmenu-test/qs <<'SH'
#!/bin/sh
reply=$("$REAL_QS" "$@") || exit
[ "$reply" = true ] && touch /tmp/dmenu-ready
printf '%s\n' "$reply"
SH
chmod +x /tmp/dmenu-test/qs
start_dmenu() {
  rm -f /tmp/dmenu-ready
  printf 'alpha\n' | REAL_QS=$(command -v qs) PATH=/tmp/dmenu-test:$PATH timeout 12 \
    "$HOME/.local/bin/qs-dmenu" >/tmp/dmenu-disconnected &
  dmenu_pid=$!
  check "dmenu request accepted" test -e /tmp/dmenu-ready
}
dmenu_disconnected() {
  if wait "$dmenu_pid"; then
    return 1
  else
    [ "$?" = 1 ] && [ ! -s /tmp/dmenu-disconnected ]
  fi
}
start_dmenu
echo '// Reload while a dmenu caller is connected.' >> "$shell/shell.qml"
if dmenu_disconnected; then ok "dmenu caller disconnects on reload"; else fail "dmenu caller disconnects on reload"; fi
check "shell comes back after reload" state "s['bar']['visible']"

ipc screenshot take screen
check "screenshot saved" sh -c 'file "$HOME"/Pictures/Screenshots/*.png | grep "1280 x 720"'
check "screenshot copied" sh -c 'wl-paste -l | grep image/png'

rm "$HOME"/Pictures/Screenshots/*
ipc screenshot take region
check "region screenshot" sh -c 'file "$HOME"/Pictures/Screenshots/*.png | grep "400 x 40"'
rm "$HOME"/Pictures/Screenshots/*
# Start both captures just after a second boundary; the detached editor may save at any time.
python3 -c 'import time; time.sleep(1.02 - time.time() % 1)'
ipc screenshot take annotate
ipc screenshot take screen
check "annotate and screen save separate files" sh -c '
    annotation=$(cat /tmp/satty.path) &&
    file "$annotation" | grep -q "400 x 40" &&
    file "$HOME"/Pictures/Screenshots/*.png | grep -q "1280 x 720"'
ipc screenshot take pick
check "colour copied" clip "#9c9c9a"

python3 - "$shell/config.json" <<'PY'
import json
from pathlib import Path
import sys

path = Path(sys.argv[1])
config = json.loads(path.read_text())
config["screenshot"] = {"dir": " Screenshots"}
config["hooks"] = {"screenshot": 'printf "%s" "$QS_FILE" > /tmp/screenshot-hook'}
path.write_text(json.dumps(config))
PY
ipc shell reloadConfig
hook_path_exists() {
  local path
  path=$(cat /tmp/screenshot-hook) || return
  case $path in ' Screenshots/'*) test -s "$path";; *) return 1;; esac
}
# A reload is asynchronous, so retry the capture until the new hook and path are active.
capture_with_new_config() { hook_path_exists || { ipc screenshot take screen >/dev/null; return 1; }; }
check "screenshot hook receives the exact saved path" capture_with_new_config

echo "870,400 410x320" > /tmp/region
notify-send "Reading" "seventeen green bottles"
sleep 1
ipc screenshot take ocr
check "ocr copies text" sh -c "wl-paste | grep 'seventeen green bottles'"

echo fail >/tmp/slurp-mode
ipc screenshot record region
check "region selector failure is reported" notified "Recording failed|" 1
check "region dispatch diagnostic is preserved" grep -qx "Wayland protocol error" /tmp/recording-errors
check "selector failure does not start the recorder" test ! -e /tmp/recorder.args

ipc screenshot take region
check "screenshot selector failure is reported" notified "Screenshot failed|Wayland protocol error" 1
ipc screenshot take annotate
check "annotate selector failure is reported" notified "Screenshot failed|Could not select a region" 1
echo cancel >/tmp/slurp-mode
ipc screenshot take region
ipc screenshot take annotate
sleep 1
rm /tmp/slurp-mode
echo "600,600 40x40" > /tmp/region
ipc screenshot take ocr
check "ocr without text is reported" notified "Screenshot failed|No text found" 1
stub grim 'echo "no output found" >&2; exit 1'
hash -r
ipc screenshot take screen
check "grim failure is reported" notified "Screenshot failed|no output found" 1
rm /tmp/stub/grim
hash -r
check "cancelled screenshots stay quiet" notified "Screenshot failed|" 4
echo "870,400 410x320" > /tmp/region

mkdir -p "$HOME/Videos"
touch "$HOME/Videos/Recordings"
ipc screenshot record screen
check "recording reports an unwritable output path" notified "Recording failed|" 2
check "recorder never runs when output setup fails" test ! -e /tmp/recorder.args
rm "$HOME/Videos/Recordings"
mkdir "$HOME/Videos/Recordings"
# Seed all old-style names around the capture time, as if the clock repeated.
for offset in $(seq 0 30); do
  printf 'previous\n' > "$HOME/Videos/Recordings/$(date -d "+$offset seconds" +%Y-%m-%d_%H-%M-%S).mp4"
done

echo cancel >/tmp/slurp-mode
ipc screenshot record region
ipc launcher toggle
type_in "stop recording"
check "cancelling region selection never runs the recorder" test ! -e /tmp/recorder.args
ipc screenshot record screen
check "recording starts" state "s['recording']"
check "cancelling region selection adds no failure notification" notified "Recording failed|" 2
check "recorder arguments" grep -- "-o HEADLESS-1 -f .*mp4" /tmp/recorder.args
enter
check "open launcher offers Stop recording after index rebuild" state "not s['recording']"

rm /tmp/slurp-mode
ipc screenshot record region
check "selected region starts recording" state "s['recording']"
check "recorder receives selected geometry" grep -F -- "-g 870,400 410x320" /tmp/recorder.args
ipc screenshot stopRecording
check "region recording stops" state "not s['recording']"
check "colliding timestamp names preserve earlier recordings" sh -c '
    cd "$HOME/Videos/Recordings" || exit
    [ "$(grep -lFx previous -- *-??.mp4 | wc -l)" -eq 31 ] &&
    [ "$(grep -lFx recorded -- *.??????.mp4 | wc -l)" -eq 2 ]'

ipc bar toggle
check "bar hides" state "not s['bar']['visible']"
ipc bar toggle
check "bar shows" state "s['bar']['visible']"

ipc session lock
check "locks" state "s['session']['locked'] and s['session']['secure']"
type_in "nope"
enter
check "wrong password refused" state "s['session']['locked'] and s['session']['failure'] == 'wrong password'"
check "no fingerprint without a reader" state "not s['fingerprint']['enrolled']"
shot lock
type_in "letmein"
enter
check "password unlocks" state "not s['session']['locked'] and not s['session']['secure']"
ipc session lock
check "locks for a fast retry" state "s['session']['secure']"
type_in "nope"
wtype -s 300 -k Return -s 200 "letmein" -s 100 -k Return -s 200
check "a retry during the check waits" state "s['session']['locked'] and s['session']['failure'] == 'wrong password'"
enter
check "the waiting password was kept" state "not s['session']['locked'] and not s['session']['secure']"

check "sleep waits for the lock screen" holds_sleep "inhibit sleep delay"
check "unlocked hint" hint False
touch /tmp/reject-hint
logind TestSleep b true
check "locks before sleep" state "s['session']['secure']"
check "lets go of sleep once locked" holds_sleep released
check "logind rejected the first lock hint" grep -qx "rejected hint True" /tmp/logind.log
check "locked hint is retried without a state change" hint True
logind TestSleep b false
type_in "letmein"
enter
check "unlocks after sleep" state "not s['session']['locked']"
check "holds sleep again" holds_sleep "inhibit sleep delay"
check "lock hint cleared after sleep" hint False

touch /tmp/defer-hint-reply
ipc session lock
check "logind applies lock hint before losing the reply" grep -qx "deferred hint True" /tmp/logind.log
logind TestSession ss /org/freedesktop/login1/session/_31 Unlock
check "unlocks while the hint call is pending" state "not s['session']['locked']"
logind TestFailHint
check "failed reply does not leave logind locked" hint False

logind TestSession ss /org/freedesktop/login1/session/_39 Lock
sleep 1
check "ignores other sessions" state "not s['session']['locked']"
logind TestSession ss /org/freedesktop/login1/session/_31 Lock
check "loginctl locks" state "s['session']['secure']"
logind TestSession ss /org/freedesktop/login1/session/_31 Unlock
check "loginctl unlocks" state "not s['session']['locked']"
pkill -x gdbus
sleep 2
logind TestSleep b true
check "locks after the monitor restarts" state "s['session']['secure']"
type_in "letmein"
enter
check "unlocks again" state "not s['session']['locked']"
ipc launcher toggle
type_in "suspend"
enter
check "suspends" grep -qx suspend /tmp/systemctl.args

# A script stands in for the reader: it answers once /tmp/finger exists.
stub fprintd-list "echo \" - #0: right-index-finger\""
printf '#!/bin/sh\necho "Place your finger on the reader"\nuntil [ -e /tmp/finger ]; do sleep 0.2; done\n' > /tmp/reader
chmod +x /tmp/reader
echo "auth required pam_exec.so quiet stdout /tmp/reader" > "$shell/pam/fingerprint"
ipc session lock
check "fingerprint offered" state "s['session']['secure'] and s['fingerprint']['enrolled']"
shot lock-fingerprint
type_in "letmein"
enter
check "password unlocks beside the reader" state "not s['session']['locked']"
ipc session lock
check "locks again" state "s['session']['secure'] and s['fingerprint']['enrolled']"
touch /tmp/finger
check "finger unlocks" state "not s['session']['locked'] and not s['session']['secure']"

echo "auth required pam_deny.so" > "$shell/pam/fingerprint"
ipc session lock
check "broken reader leaves the password" state "s['session']['secure'] and not s['fingerprint']['enrolled']"
type_in "letmein"
enter
check "password unlocks without a reader" state "not s['session']['locked']"

# Expected without hardware, a login session or saved state, or from "test drop".
quiet='Socket error for Watch.*PeerClosedError|org\.(bluez|freedesktop\.UPower)|quickshell\.(network|bluetooth|service\.(upower|powerprofiles|pipewire|polkit|sni|mpris))|File does not exist|qt\.qpa\.wayland\.textinput|qt\.qpa\.wayland.*wl_keyboard\.leave|host portal'
sed 's/\x1b\[[0-9;]*m//g' /tmp/shell.log | grep -E 'WARN|ERROR' | grep -vE "$quiet" > /tmp/unexpected
if [ -s /tmp/unexpected ]; then fail "clean shell log" "$(sort -u /tmp/unexpected | head -8)"; else ok "clean shell log"; fi

# Mango stays locked when its lock client dies, so the relaunched shell has to lock again.
ipc session lock
check "locks before the crash" state "s['session']['secure']"
check "logind knows before the crash" hint True
kill -SEGV "$shell_pid"
check "locks again after a crash" state "s['session']['secure']"
check "the crash relaunched the shell" grep -q "Quickshell has been restarted" /tmp/shell.log
check "logind still says locked" hint True
type_in "letmein"
enter
check "unlocks after a crash" state "not s['session']['locked']"
check "lock hint cleared after a crash" hint False

start_wallpaper_picker() {
  rm -f /tmp/wallpaper-picker-started
  ipc launcher toggle
  type_in "set wallpaper"
  enter
  check "launcher opened the Yazi chooser" test -e /tmp/wallpaper-picker-started
}
picker_closed() {
  flock -n "$XDG_RUNTIME_DIR/qs-wallpaper.lock" sh -c '
    test -z "$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -type d -name "qs-wallpaper.*" -print -quit)"'
}
choose_wallpaper() {
  start_wallpaper_picker
  check "chooser closes and cleans up" picker_closed
}

mkdir /tmp/wallpaper-rotation
grim -g '5,250 1x1' /tmp/wallpaper-rotation/rotation.png
python3 - "$shell/config.json" <<'PY'
import json
from pathlib import Path
import sys

path = Path(sys.argv[1])
config = json.loads(path.read_text())
config["wallpaper"] = {"dir": "/tmp/wallpaper-rotation", "interval": 1}
path.write_text(json.dumps(config))
PY
ipc shell reloadConfig
check "wallpaper rotation started" state "s['wallpaper'] == '/tmp/wallpaper-rotation/rotation.png'"

picked='/tmp/Picked #1%.ppm'
printf 'P6\n1 1\n255\n\000\377\377' >"$picked"
printf '%s' "$picked" >/tmp/wallpaper-choice
touch /tmp/hold-wallpaper-picker
start_wallpaper_picker
start_dmenu
echo '// Reload while the Yazi chooser is open.' >> "$shell/shell.qml"
if dmenu_disconnected; then ok "shell reloaded with chooser open"; else fail "shell reloaded with chooser open"; fi
check "shell is ready for the chooser result" state "s['bar']['visible']"
rm /tmp/hold-wallpaper-picker
check "chooser cleans up after reload" picker_closed
check "chooser applies wallpaper after reload" wallpaper_color 00ffff

prefix=/tmp/Wrong.ppm
ambiguous="$prefix"$'\ncopy.ppm'
printf 'P6\n1 1\n255\n\377\000\377' >"$prefix"
cp "$picked" "$ambiguous"
printf '%s' "$ambiguous" >/tmp/wallpaper-choice
choose_wallpaper
check "newline in chooser path is rejected" state "'Wallpaper not changed' in s['notifications']['popups'] and s['wallpaper'] == '/tmp/Picked #1%.ppm'"
rm /tmp/wallpaper-choice
choose_wallpaper
check "cancelling preserves the chosen wallpaper" wallpaper_color 00ffff

printf '%s' /tmp/region >/tmp/wallpaper-choice
choose_wallpaper
check "bad image is rejected" state "s['notifications']['popups'].count('Wallpaper not changed') == 2"
check "bad image leaves the wallpaper intact" wallpaper_color 00ffff
ipc wallpaper set /tmp/region
check "a file that is no image is rejected from a script" notified "Wallpaper not changed|Choose a readable image file" 2
ipc wallpaper set /tmp/no-such-image.png
check "a missing image is rejected from a script" notified "Wallpaper not changed|Choose a readable image file" 3
check "bad images set by a script are not saved" state "s['wallpaper'] == '/tmp/Picked #1%.ppm'"

ipc session lock
check "locks with selected wallpaper" state "s['session']['secure']"
check "chosen wallpaper displays on lock screen" wallpaper_color 00ffff
type_in "letmein"
enter
check "unlocks after wallpaper check" state "not s['session']['locked']"

saved_wallpaper() {
  python3 -c 'import json, os, pathlib, sys
state = next(pathlib.Path(os.environ["XDG_STATE_HOME"]).rglob("wallpaper.json"))
sys.exit(json.loads(state.read_text())["selection"] != sys.argv[1])' "$1"
}
check "chosen wallpaper is saved to disk" saved_wallpaper "$picked"
printf '%s' "$prefix" >/tmp/wallpaper-choice
touch /tmp/hold-wallpaper-picker
start_wallpaper_picker
start_dmenu
kill "$shell_pid"
wait "$shell_pid" 2>/dev/null
if dmenu_disconnected; then ok "dmenu caller disconnects on shell exit"; else fail "dmenu caller disconnects on shell exit"; fi
rm /tmp/hold-wallpaper-picker
qs -p "$shell" > /tmp/restarted-shell.log 2>&1 &
shell_pid=$!
check "shell starts again after exit" state "s['bar']['visible']"
check "choice made during a restart is applied" wallpaper_color ff00ff
check "chooser cleans up after a restart" picker_closed
ipc wallpaper next
check "next wallpaper resumes rotation" state "s['wallpaper'] == '/tmp/wallpaper-rotation/rotation.png'"
check "resumed rotation is saved to disk" saved_wallpaper ""

start_dmenu
echo '// Reload after returning to wallpaper rotation.' >> "$shell/shell.qml"
if dmenu_disconnected; then ok "shell reloaded after resuming rotation"; else fail "shell reloaded after resuming rotation"; fi
check "rotation survives a reload" state "s['wallpaper'] == '/tmp/wallpaper-rotation/rotation.png'"

mkdir /tmp/wallpaper-replacement
cp /tmp/wallpaper-rotation/rotation.png /tmp/wallpaper-replacement/new.png
python3 - "$shell/config.json" <<'PY'
import json
from pathlib import Path
import sys

path = Path(sys.argv[1])
config = json.loads(path.read_text())
config["wallpaper"] = {"dir": "/tmp/wallpaper-replacement", "interval": 0}
path.write_text(json.dumps(config))
PY
ipc shell reloadConfig
check "switching folders rescans with timer disabled" state "s['wallpaper'] == '/tmp/wallpaper-replacement/new.png'"

for _ in $(seq 5); do ipc wallpaper set "$prefix"; done
ipc wallpaper set "$picked"
check "the latest of overlapping changes wins" saved_wallpaper "$picked"

rm "$picked"
kill "$shell_pid"
wait "$shell_pid" 2>/dev/null
qs -p "$shell" > /tmp/restarted-shell.log 2>&1 &
shell_pid=$!
check "a deleted wallpaper falls back to the folder" state "s['wallpaper'] == '/tmp/wallpaper-replacement/new.png'"

echo "smoke: $fails failed"

# Ends the session, so the outer half checks it. Both presses come from one keyboard:
# replacing it in between would reset the confirmation.
ipc launcher toggle
type_in "log out"
wtype -s 300 -k Return -s 700 -k Return -s 2000
