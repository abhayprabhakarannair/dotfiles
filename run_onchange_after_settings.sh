#!/bin/sh
# Sorts after install-mise.sh, so failing here doesn't keep mise from being installed.
set -e

command -v gsettings >/dev/null 2>&1 || exit 0
# Without a session bus, as over SSH, gsettings saves nothing and still exits 0.
if [ -z "$DBUS_SESSION_BUS_ADDRESS" ] && ! [ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/bus" ]; then
    echo "no session bus, run chezmoi apply again from the desktop" >&2
    exit 1
fi

gio mime inode/directory yazi.desktop >/dev/null 2>&1 || true

s=org.gnome.desktop.interface
save_setting() {
    gsettings set "$s" "$1" "$2"
    if [ "$(gsettings get "$s" "$1")" != "$2" ]; then
        echo "desktop setting was not saved: $1" >&2
        exit 1
    fi
}

color_scheme=$(gsettings get "$s" color-scheme)
if [ "$color_scheme" = "'default'" ]; then
    save_setting gtk-theme "'adw-gtk3-dark'"
    save_setting icon-theme "'Papirus-Dark'"
    # Keep the defaults eligible for a retry until all three writes succeed.
    save_setting color-scheme "'prefer-dark'"
fi
save_setting font-name "'Inter 11'"
save_setting monospace-font-name "'BlexMono Nerd Font 11'"
save_setting cursor-theme "'Bibata-Modern-Classic'"
save_setting cursor-size 24
