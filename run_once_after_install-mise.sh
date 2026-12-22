#!/bin/sh
# mise updates itself, so it lives in $HOME instead of the os image.
set -eu

[ -x "$HOME/.local/bin/mise" ] && exit 0
installer=$(curl -fsSL https://mise.run)
sh -c "$installer"
