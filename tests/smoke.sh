#!/bin/bash
# Starts the real shell in a headless session and uses it like a person would.
if [ -z "$IN_SESSION" ]; then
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
stub slurp "cat /tmp/region"
stub satty "cat > /tmp/satty.png; echo \"\$*\" > /tmp/satty.args"
stub hyprpicker "printf \"#9c9c9a\" | wl-copy; echo \"#9c9c9a\""
stub wf-recorder "echo \"\$*\" > /tmp/recorder.args; exec python3 -c \"import signal; signal.signal(2, lambda *_: exit()); signal.pause()\""
echo "0,0 400x40" > /tmp/region
stub systemctl "echo \"\$*\" >> /tmp/systemctl.args"
PATH=/tmp/stub:$PATH

export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
python3 /src/tests/fake-logind.py /tmp/logind.log &
logind() { busctl --system call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$@"; }
holds_sleep() { [ "$(grep -E "^(inhibit|released)" /tmp/logind.log | tail -1)" = "$1" ] || { cat /tmp/logind.log; false; }; }
hint() { [ "$(grep "^hint" /tmp/logind.log | tail -1)" = "hint $1" ] || { cat /tmp/logind.log; false; }; }
check "logind stand-in" busctl --system status org.freedesktop.login1

qs -p "$shell" > /tmp/shell.log 2>&1 &
wtype -s 600000 & # keeps the seat's keyboard alive between the short wtype calls
ipc() { qs -p "$shell" ipc call "$@"; }
state() { ipc shell status | python3 -c "import json,sys; s=json.load(sys.stdin); sys.exit(0 if ($1) else str($1) + ' ' + json.dumps(s)[:600])"; }
# The keyboard needs a moment to get focus before the first key.
type_in() { wtype -s 700 "$1" -s 500; }
enter() { wtype -s 300 -k Return -s 300; }
clip() { [ "$(wl-paste -n 2>&1)" = "$1" ] || { wl-paste; false; }; }
shot() { sleep 0.5; grim "/out/$1.png"; }
setting() { [ "$(gsettings get org.gnome.desktop.interface "$1")" = "'$2'" ]; }

check "shell starts" state "s['bar']['visible']"
check "mango state" state "s['mango']['tagCount'] == 9 and s['mango']['focused'] == 'HEADLESS-1'"
check "mango layouts" state "'scroller' in s['mango']['layouts']"
check "bar content fits" state "s['bar']['contentFits']"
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

ipc screenshot take screen
check "screenshot saved" sh -c 'file "$HOME"/Pictures/Screenshots/*.png | grep "1280 x 720"'
check "screenshot copied" sh -c 'wl-paste -l | grep image/png'

rm "$HOME"/Pictures/Screenshots/*
ipc screenshot take region
check "region screenshot" sh -c 'file "$HOME"/Pictures/Screenshots/*.png | grep "400 x 40"'
ipc screenshot take annotate
check "annotate opens the editor" sh -c "file /tmp/satty.png | grep '400 x 40' && grep -- --output-filename /tmp/satty.args"
ipc screenshot take pick
check "colour copied" clip "#9c9c9a"

echo "870,400 410x320" > /tmp/region
notify-send "Reading" "seventeen green bottles"
sleep 1
ipc screenshot take ocr
check "ocr copies text" sh -c "wl-paste | grep 'seventeen green bottles'"

ipc screenshot record screen
check "recording starts" state "s['recording']"
ipc screenshot stopRecording
check "recording stops" state "not s['recording']"
check "recorder arguments" grep -- "-o HEADLESS-1 -f .*mp4" /tmp/recorder.args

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

check "sleep waits for the lock screen" holds_sleep "inhibit sleep delay"
check "unlocked hint" hint False
logind TestSleep b true
check "locks before sleep" state "s['session']['secure']"
check "lets go of sleep once locked" holds_sleep released
check "locked hint" hint True
logind TestSleep b false
type_in "letmein"
enter
check "unlocks after sleep" state "not s['session']['locked']"
check "holds sleep again" holds_sleep "inhibit sleep delay"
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

# Expected without hardware, a login session or saved state.
quiet='org\.(bluez|freedesktop\.UPower)|quickshell\.(network|bluetooth|service\.(upower|powerprofiles|pipewire|polkit|sni|mpris))|File does not exist|qt\.qpa\.wayland\.textinput|qt\.qpa\.wayland.*wl_keyboard\.leave|host portal'
sed 's/\x1b\[[0-9;]*m//g' /tmp/shell.log | grep -E 'WARN|ERROR' | grep -vE "$quiet" > /tmp/unexpected
if [ -s /tmp/unexpected ]; then fail "clean shell log" "$(sort -u /tmp/unexpected | head -8)"; else ok "clean shell log"; fi

echo "smoke: $fails failed"

# Ends the session, so the outer half checks it. Both presses come from one keyboard:
# replacing it in between would reset the confirmation.
ipc launcher toggle
type_in "log out"
wtype -s 300 -k Return -s 700 -k Return -s 2000
