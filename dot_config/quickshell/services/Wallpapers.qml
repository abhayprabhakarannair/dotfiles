pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property bool rotating: Config.wallpaper.dir !== ""
    readonly property string current: state.selection || (rotating ? state.path : "") || Config.wallpaper.file
    readonly property string currentUrl: imageUrl(current)

    function imageUrl(path: string): string {
        return path.startsWith("/") ? "file://" + path.split("/").map(encodeURIComponent).join("/") : path;
    }

    function choose(): void {
        const home = Quickshell.env("HOME");
        Quickshell.execDetached([home + "/.local/bin/qs-wallpaper-picker",
            Config.wallpaper.dir || home + "/Pictures", Quickshell.shellPath("shell.qml")]);
    }

    function select(path: string): void {
        validator.candidate = path;
    }

    function next(): void {
        scan(false);
    }

    function set(path: string): void {
        validator.candidate = "";
        state.selection = path;
        Hooks.run("wallpaperChanged", { QS_FILE: current });
    }

    // Listed each time, so images added to the folder join in.
    function scan(keep: bool): void {
        if (!rotating || lister.running)
            return;
        lister.keep = keep;
        lister.directory = Config.wallpaper.dir;
        lister.selection = state.selection;
        lister.exec(["find", "-L", lister.directory, "-maxdepth", "1", "-type", "f", "-print0"]);
    }

    function pick(images: var): void {
        if (images.length === 0) {
            console.warn("wallpaper: no images in", Config.wallpaper.dir);
            return;
        }
        if (lister.keep && images.includes(state.path))
            return;
        const others = images.filter(image => image !== current);
        const pool = others.length > 0 ? others : images;
        state.path = pool[Math.floor(Math.random() * pool.length)];
        set("");
    }

    function start(): void {
        if (!state.selection)
            scan(true);
    }

    onRotatingChanged: if (rotating) start()

    Timer {
        interval: Config.wallpaper.interval * 1000
        running: root.rotating && state.selection === "" && Config.wallpaper.interval > 0
        repeat: true
        onTriggered: root.next()
    }

    Process {
        id: lister
        property bool keep: false
        property string directory: ""
        property string selection: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lister.directory !== Config.wallpaper.dir || lister.selection !== state.selection)
                    return;
                const images = text.split("\0").filter(path => /\.(png|jpe?g|webp|svg|bmp|gif)$/i.test(path)).sort();
                root.pick(images);
            }
        }
    }

    Image {
        id: validator
        property string candidate: ""
        source: root.imageUrl(candidate)
        sourceSize: Qt.size(1, 1)
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Ready) {
                root.set(candidate);
            } else if (status === Image.Error) {
                Notifs.post("Wallpaper not changed", "Choose a readable image file", true);
                candidate = "";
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
            property string selection: ""
        }
    }
}
