# Shared by the suites; runs inside the container.
export HOME=/tmp/home XDG_RUNTIME_DIR=/tmp/run LANG=C.UTF-8
unset XDG_CONFIG_HOME XDG_STATE_HOME
mkdir -p "$HOME/.config" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
shell=$HOME/.config/quickshell
fails=0

ok() { echo "ok    $1"; }
fail() { echo "FAIL  $1${2:+: $2}"; fails=$((fails + 1)); }

# check NAME COMMAND...: retries for up to 8 seconds.
check() {
  local name=$1 i
  shift
  for i in $(seq 40); do
    if "$@" >/tmp/check 2>&1; then ok "$name"; return; fi
    sleep 0.2
  done
  fail "$name" "$(tail -c 300 /tmp/check)"
}

chezmoi apply --source /src --force --exclude=scripts,encrypted || { fail "chezmoi apply"; exit 1; }
