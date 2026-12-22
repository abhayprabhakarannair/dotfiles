pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool dark: true
    readonly property string mode: dark ? "dark" : "light"

    readonly property JsonObject colors: adapter.colors
    readonly property JsonObject font: adapter.font
    readonly property int borderWidth: adapter.borderWidth
    readonly property JsonObject motion: adapter.motion

    function reload(): void {
        file.reload();
    }

    function toggle(): void {
        setMode(dark ? "light" : "dark");
    }

    function setMode(next: string): void {
        const gtk = next === "dark" ? "adw-gtk3-dark" : "adw-gtk3";
        const icons = next === "dark" ? "Papirus-Dark" : "Papirus-Light";
        Quickshell.execDetached(["sh", "-c", [
            'gsettings set org.gnome.desktop.interface color-scheme "prefer-$1"',
            'gsettings set org.gnome.desktop.interface gtk-theme "$2"',
            'gsettings set org.gnome.desktop.interface icon-theme "$3"'
        ].join("\n"), "sh", next, gtk, icons]);
    }

    // Mango reads its border colours from a state file that follows the mode.
    function syncMango(): void {
        Quickshell.execDetached(["sh", "-c", [
            'd="${XDG_STATE_HOME:-$HOME/.local/state}/mango"',
            'mkdir -p "$d"',
            'cp "${XDG_CONFIG_HOME:-$HOME/.config}/mango/themes/$1.conf" "$d/theme.conf"',
            'mmsg dispatch reload_config'
        ].join(" && "), "sh", mode]);
    }

    property bool known: false

    Process {
        running: true
        command: ["sh", "-c", "gsettings get org.gnome.desktop.interface color-scheme; exec gsettings monitor org.gnome.desktop.interface color-scheme"]
        stdout: SplitParser {
            onRead: line => {
                const next = !line.includes("prefer-light");
                if (root.known && next === root.dark)
                    return;
                root.dark = next;
                root.known = true;
                root.syncMango();
            }
        }
    }

    FileView {
        id: file
        path: Quickshell.shellPath("palettes/" + root.mode + ".json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: adapter

            property JsonObject colors: JsonObject {
                property color background
                property color foreground
                property color muted
                property color accent
                property color warning
                property color critical
            }
            property JsonObject font: JsonObject {
                property string family
                property real size
            }
            property int borderWidth
            property JsonObject motion: JsonObject {
                property JsonObject enter: JsonObject {
                    property int duration
                    property list<real> curve
                }
                property JsonObject exit: JsonObject {
                    property int duration
                    property list<real> curve
                }
                property JsonObject move: JsonObject {
                    property int duration
                    property list<real> curve
                }
                property JsonObject effect: JsonObject {
                    property int duration
                    property list<real> curve
                }
            }
        }
    }
}
