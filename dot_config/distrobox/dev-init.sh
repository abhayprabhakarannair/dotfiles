#!/bin/sh
set -eu

keys=/usr/share/keyrings
lists=/etc/apt/sources.list.d

[ -f "$lists/claude-desktop.list" ] || {
    curl -fsSL https://downloads.claude.ai/claude-desktop/key.asc -o "$keys/claude-desktop-archive-keyring.asc"
    echo "deb [signed-by=$keys/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main" > "$lists/claude-desktop.list"
}

[ -f "$lists/mise.list" ] || {
    curl -fsSL https://mise.jdx.dev/gpg-key.pub -o "$keys/mise-archive-keyring.asc"
    echo "deb [signed-by=$keys/mise-archive-keyring.asc] https://mise.jdx.dev/deb stable main" > "$lists/mise.list"
}

if ! command -v claude-desktop >/dev/null || ! command -v mise >/dev/null; then
    apt-get update
    apt-get install -y claude-desktop mise
fi
