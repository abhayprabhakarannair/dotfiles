pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property bool rotating: Config.wallpaper.dir !== ""
    // Set over IPC while not rotating; forgotten on restart.
    property string override: ""
    readonly property var current: rotating && state.path !== "" ? state.path
        : override !== "" ? override : Config.wallpaper.file

    // Listed each time, so images added to the folder join in.
    function next(): void {
        if (rotating && !lister.running)
            lister.exec(["find", "-L", Config.wallpaper.dir, "-maxdepth", "1", "-type", "f"]);
    }

    function set(path: string): void {
        if (rotating)
            state.path = path;
        else
            override = path;
        Hooks.run("wallpaperChanged", { QS_FILE: path });
    }

    // At startup, keep the saved image while it is still in the folder.
    function pick(images: var, keep: bool): void {
        if (images.length === 0) {
            console.warn("wallpaper: no images in", Config.wallpaper.dir);
            return;
        }
        if (keep && images.includes(state.path))
            return;
        const others = images.filter(image => image !== state.path);
        const pool = others.length > 0 ? others : images;
        set(pool[Math.floor(Math.random() * pool.length)]);
    }

    function start(): void {
        lister.keep = true;
        next();
    }

    onRotatingChanged: if (rotating) start()

    Timer {
        interval: Config.wallpaper.interval * 1000
        running: root.rotating && Config.wallpaper.interval > 0
        repeat: true
        onTriggered: root.next()
    }

    Process {
        id: lister
        property bool keep: false
        stdout: StdioCollector {
            onStreamFinished: {
                const images = text.split("\n").filter(path => /\.(png|jpe?g|webp|svg|bmp|gif)$/i.test(path)).sort();
                root.pick(images, lister.keep);
                lister.keep = false;
            }
        }
    }

    FileView {
        path: Quickshell.statePath("wallpaper.json")
        blockLoading: true
        Component.onCompleted: text()
        onAdapterUpdated: writeAdapter()
        onLoaded: if (root.rotating) root.start()
        onLoadFailed: if (root.rotating) root.start()

        JsonAdapter {
            id: state
            property string path: ""
        }
    }
}
