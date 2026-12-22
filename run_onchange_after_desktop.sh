#!/bin/sh
command -v gsettings >/dev/null 2>&1 || exit 0

gio mime inode/directory yazi.desktop >/dev/null 2>&1 || true

s=org.gnome.desktop.interface
if [ "$(gsettings get $s color-scheme)" = "'default'" ]; then
    gsettings set $s color-scheme prefer-dark
    gsettings set $s gtk-theme adw-gtk3-dark
    gsettings set $s icon-theme Papirus-Dark
fi
gsettings set $s font-name 'Inter 11'
gsettings set $s monospace-font-name 'JetBrainsMono Nerd Font 11'
gsettings set $s cursor-theme Bibata-Modern-Classic
gsettings set $s cursor-size 24
