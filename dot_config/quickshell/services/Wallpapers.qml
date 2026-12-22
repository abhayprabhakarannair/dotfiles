pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property string directory: Config.wallpaper.dir
    readonly property bool rotating: directory !== ""
    // A saved image that no longer loads, so something else shows instead.
    property string missing: ""
    readonly property string selection: state.selection === missing ? "" : state.selection
    readonly property string current: selection || (rotating ? state.path : "") || Config.wallpaper.file
    readonly property string currentUrl: imageUrl(current)

    function imageUrl(path: string): string {
        return path.startsWith("/") ? "file://" + path.split("/").map(encodeURIComponent).join("/") : path;
    }

    function choose(): void {
        const home = Quickshell.env("HOME");
        Quickshell.execDetached([home + "/.local/bin/qs-wallpaper-picker",
            directory || home + "/Pictures"]);
    }

    function next(): void {
        scan(false);
    }

    function set(path: string): void {
        if (path === "") {
            checker.path = "";
            apply("");
        } else {
            check(path, true);
        }
    }

    function check(path: string, saving: bool): void {
        checker.path = "";
        checker.saving = saving;
        checker.path = path;
    }

    function apply(path: string): void {
        state.selection = path;
        missing = "";
        stateFile.writeAdapter();
        Hooks.run("wallpaperChanged", { QS_FILE: current });
    }

    // Listed each time, so images added to the folder join in.
    function scan(keep: bool): void {
        if (!rotating || lister.running)
            return;
        lister.keep = keep;
        lister.directory = directory;
        lister.selection = state.selection;
        lister.exec(["find", "-L", lister.directory, "-maxdepth", "1", "-type", "f", "-print0"]);
    }

    function pick(images: var): void {
        if (images.length === 0) {
            console.warn("wallpaper: no images in", directory);
            return;
        }
        if (lister.keep && images.includes(state.path))
            return;
        const others = images.filter(image => image !== current);
        const pool = others.length > 0 ? others : images;
        state.path = pool[Math.floor(Math.random() * pool.length)];
        apply("");
    }

    function start(): void {
        if (!selection)
            scan(true);
    }

    onDirectoryChanged: start()

    Timer {
        interval: Config.wallpaper.interval * 1000
        running: root.rotating && root.selection === "" && Config.wallpaper.interval > 0
        repeat: true
        onTriggered: root.next()
    }

    Process {
        id: lister
        property bool keep: false
        property string directory: ""
        property string selection: ""
        stdout: StdioCollector { id: paths }
        onExited: code => {
            if (lister.directory !== root.directory) {
                root.start();
            } else if (code === 0 && lister.selection === state.selection) {
                const images = paths.text.split("\0").filter(path => /\.(png|jpe?g|webp|svg|bmp|gif)$/i.test(path)).sort();
                root.pick(images);
            }
        }
    }

    // Loads an image before it is saved, and the saved one at startup.
    Image {
        id: checker
        property string path: ""
        property bool saving: false
        source: root.imageUrl(path)
        sourceSize: Qt.size(1, 1)
        asynchronous: true
        cache: false
        onStatusChanged: {
            if (status === Image.Ready && saving) {
                root.apply(path);
            } else if (status === Image.Error && saving) {
                Notifs.post("Wallpaper not changed", "Choose a readable image file", true);
            } else if (status === Image.Error) {
                root.missing = path;
                root.start();
            }
        }
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("wallpaper.json")
        blockLoading: true
        Component.onCompleted: text()
        onSaveFailed: Notifs.post("Wallpaper not saved", "Could not save the wallpaper state", true)
        onLoaded: state.selection ? root.check(state.selection, false) : root.start()
        onLoadFailed: root.start()

        JsonAdapter {
            id: state
            property string path: ""
            property string selection: ""
        }
    }
}
