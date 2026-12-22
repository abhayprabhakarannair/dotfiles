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

exit $((fails > 0))
