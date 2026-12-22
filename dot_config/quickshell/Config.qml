pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property alias bar: adapter.bar
    readonly property alias clock: adapter.clock
    readonly property alias steps: adapter.steps
    readonly property alias battery: adapter.battery
    readonly property alias osd: adapter.osd
    readonly property alias system: adapter.system
    readonly property alias notifications: adapter.notifications
    readonly property alias idle: adapter.idle
    readonly property alias launcher: adapter.launcher
    readonly property alias screenshot: adapter.screenshot
    readonly property alias wallpaper: adapter.wallpaper
    readonly property alias hooks: adapter.hooks
    readonly property alias scale: adapter.scale

    function reload(): void {
        file.reload();
    }

    FileView {
        id: file
        path: Quickshell.shellPath("config.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        // blockLoading only applies to reads; this one makes the first load synchronous.
        Component.onCompleted: text()

        JsonAdapter {
            id: adapter

            property JsonObject bar: JsonObject {
                property int visibleTags: 3
                property var screenNames: []
            }

            property JsonObject clock: JsonObject {
                property string format: "hh:mm"
                property string dateFormat: "dddd d MMMM yyyy"
            }

            property JsonObject steps: JsonObject {
                property int volume: 5
                property int brightness: 5
            }

            property JsonObject battery: JsonObject {
                property int low: 20
                property int critical: 10
            }

            property JsonObject osd: JsonObject {
                property int timeout: 3000
            }

            property JsonObject system: JsonObject {
                property int interval: 3000
                property int processInterval: 2000
                property int processCount: 6
                property int warning: 70
                property int critical: 90
            }

            property JsonObject notifications: JsonObject {
                property int timeout: 5000
                property int maxPopups: 3
                property int columns: 44
                property string sound: ""
            }

            property JsonObject idle: JsonObject {
                property int lock: 300
                property int screenOff: 360
            }

            property JsonObject launcher: JsonObject {
                property int rows: 8
                property int columns: 102
                property var terminal: ["ghostty", "-e"]
                property string emojiData: "/usr/share/unicode/emoji/emoji-test.txt"
            }

            property JsonObject screenshot: JsonObject {
                property string dir: Quickshell.env("HOME") + "/Pictures/Screenshots"
                property string recordingDir: Quickshell.env("HOME") + "/Videos/Recordings"
                property bool recordAudio: false
                property var ocrLanguages: ["eng"]
            }

            property real scale: 1.0
            property JsonObject wallpaper: JsonObject {
                property string file: ""
                // Rotates through this folder when set.
                property string dir: ""
                property int interval: 1800
            }

            property var hooks: ({})
        }
    }
}
