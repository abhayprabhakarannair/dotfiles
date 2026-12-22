#!/bin/sh
# Sorts after install-mise.sh, so failing here doesn't keep mise from being installed.
command -v gsettings >/dev/null 2>&1 || exit 0
# Without a session bus, as over SSH, gsettings saves nothing and still exits 0.
if [ -z "$DBUS_SESSION_BUS_ADDRESS" ] && ! [ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/bus" ]; then
    echo "no session bus, run chezmoi apply again from the desktop" >&2
    exit 1
fi

gio mime inode/directory yazi.desktop >/dev/null 2>&1 || true

s=org.gnome.desktop.interface
if [ "$(gsettings get $s color-scheme)" = "'default'" ]; then
    gsettings set $s color-scheme prefer-dark
    gsettings set $s gtk-theme adw-gtk3-dark
    gsettings set $s icon-theme Papirus-Dark
fi
gsettings set $s font-name 'Inter 11'
gsettings set $s monospace-font-name 'BlexMono Nerd Font 11'
gsettings set $s cursor-theme Bibata-Modern-Classic
gsettings set $s cursor-size 24

# chezmoi won't run this again once it succeeds.
if [ "$(gsettings get $s cursor-theme)" != "'Bibata-Modern-Classic'" ]; then
    echo "desktop settings were not saved" >&2
    exit 1
fi
