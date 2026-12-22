pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property string directory: Config.wallpaper.dir
    readonly property bool rotating: directory !== ""
    readonly property string current: state.selection || (rotating ? state.path : "") || Config.wallpaper.file
    readonly property string currentUrl: imageUrl(current)
    readonly property string choiceFile: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-wallpaper-choice"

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

    function finishChoice(): void {
        if (validator.request !== "") {
            state.handledChoice = validator.request;
            validator.request = "";
            validator.candidate = "";
        }
    }

    function set(path: string): void {
        finishChoice();
        apply(path);
    }

    function apply(path: string): void {
        state.selection = path;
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
        if (!state.selection)
            scan(true);
    }

    onDirectoryChanged: start()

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

    FileView {
        id: mailbox
        path: root.choiceFile
        printErrors: false
        watchChanges: true

        property bool reading: true // FileView preloads the first read.
        property bool changed: false

        function readPending(): void {
            if (!reading && changed) {
                changed = false;
                reading = true;
                reload();
            }
        }

        function readFinished(): void {
            reading = false;
            // FileView clears its in-flight operation after emitting the completion signal.
            Qt.callLater(mailbox.readPending);
        }

        onFileChanged: {
            changed = true;
            readPending();
        }
        onLoadFailed: readFinished()
        onLoaded: {
            readFinished();
            const choice = text();
            const end = choice.indexOf("\n");
            const request = choice.slice(0, end);
            if (end > 0 && request !== state.handledChoice && request !== validator.request) {
                validator.request = request;
                validator.candidate = choice.slice(end + 1);
            }
        }
    }

    Image {
        id: validator
        property string request: ""
        property string candidate: ""
        source: root.imageUrl(candidate)
        sourceSize: Qt.size(1, 1)
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Ready) {
                root.set(candidate);
            } else if (status === Image.Error) {
                root.finishChoice();
                stateFile.writeAdapter();
                Notifs.post("Wallpaper not changed", "Choose a readable image file", true);
            }
        }
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("wallpaper.json")
        blockLoading: true
        Component.onCompleted: text()
        onSaveFailed: Notifs.post("Wallpaper not saved", "Could not save the wallpaper state", true)
        onLoaded: if (root.rotating) root.start()
        onLoadFailed: if (root.rotating) root.start()

        JsonAdapter {
            id: state
            property string path: ""
            property string selection: ""
            // Commit the acknowledgement and wallpaper selection in the same atomic write.
            property string handledChoice: ""
        }
    }
}
