pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Light or dark follows the desktop's colour-scheme setting, which GTK, Ghostty
// and Firefox follow too. Mango has no such setting, so it gets a file.
Singleton {
    id: root

    readonly property bool dark: Scheme.dark
    readonly property string schema: "org.gnome.desktop.interface"

    function toggle(): void {
        const next = dark ? ["prefer-light", "adw-gtk3", "Papirus-Light"]
            : ["prefer-dark", "adw-gtk3-dark", "Papirus-Dark"];
        ["color-scheme", "gtk-theme", "icon-theme"].forEach((key, i) =>
            Quickshell.execDetached(["gsettings", "set", schema, key, next[i]]));
    }

    function apply(setting: string): void {
        Scheme.dark = !setting.includes("prefer-light");
        // Match Mango's source_optional path; its config doesn't expand XDG_STATE_HOME.
        // Mango reloads when the file changes, so leave it alone when it doesn't.
        painter.exec(["sh", "-c", 'cmp -s "$1" "$2" || cp "$1" "$2"', "sh",
            Quickshell.shellPath("../mango/themes/" + (dark ? "dark" : "light") + ".conf"),
            Quickshell.env("HOME") + "/.local/state/mango/theme.conf"]);
    }

    Process { id: painter }

    Process {
        running: true
        command: ["sh", "-c", 'gsettings get "$1" color-scheme; exec gsettings monitor "$1" color-scheme', "sh", root.schema]
        stdout: SplitParser {
            onRead: line => root.apply(line)
        }
    }
}
