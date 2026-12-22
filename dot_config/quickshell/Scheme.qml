pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// What theme.json says; Theme derives the sizes and colours in use from it.
Singleton {
    property bool dark: true

    readonly property JsonObject colors: dark ? adapter.dark : adapter.light
    readonly property alias font: adapter.font
    readonly property alias borderWidth: adapter.borderWidth
    readonly property alias motion: adapter.motion

    component Palette: JsonObject {
        property color desktop
        property color background
        property color hover
        property color border
        property color foreground
        property color muted
        property color accent
        property color fair
        property color bad
        property color warning
        property color critical
    }

    component Movement: JsonObject {
        property int duration
        property list<real> curve
    }

    function reload(): void {
        file.reload();
    }

    FileView {
        id: file
        path: Quickshell.shellPath("theme.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: adapter

            property JsonObject dark: Palette {}
            property JsonObject light: Palette {}
            property JsonObject font: JsonObject {
                property string family
                property real size
            }
            property int borderWidth
            property JsonObject motion: JsonObject {
                property JsonObject enter: Movement {}
                property JsonObject exit: Movement {}
                property JsonObject move: Movement {}
                property JsonObject effect: Movement {}
            }
        }
    }
}
