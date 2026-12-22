pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/search.mjs" as Search
import "../lib/clipboard.mjs" as Cliphist
import "../lib/format.mjs" as Format

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property int revision: 0
    property var history: []
    property var decoded: ({})
    // The preview cache is being emptied; the new list prepares its own previews.
    property bool refreshing: false
    readonly property string cacheDir: Quickshell.cachePath("clipboard")
    readonly property string pinDir: Quickshell.statePath("pins")

    function refresh(): void {
        if (lister.running)
            return;
        refreshing = true;
        decoded = {};
        // A decode still running may lose its file, so its result doesn't count.
        decoder.entry = null;
        decoder.pending = null;
        lister.exec(["sh", "-c", 'rm -rf "$1" && mkdir -p "$1" && cliphist list', "sh", cacheDir]);
    }

    function search(query: string, limit: int): var {
        root.revision;
        const boosts = {};
        for (let i = 0; i < pins.items.length; i++)
            boosts["pin:" + i] = 1000;
        return index.search(query, limit, boosts);
    }

    function rebuild(): void {
        index.clear();
        pins.items.forEach((pin, i) => {
            const entry = Object.assign({ pin: i, glyph: Icons.pin }, pin);
            index.add(entry, entry.name, [], "pin:" + i);
        });
        for (const entry of history)
            index.add(entry, entry.name, [], "");
        revision++;
    }

    function copy(entry: var): void {
        if (entry.pin === undefined)
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", entry.id]);
        else if (entry.file)
            Quickshell.execDetached(["sh", "-c", 'wl-copy -t "image/$2" < "$1"', "sh", entry.file, entry.ext]);
        else
            copier.copy(entry.text);
    }

    function togglePin(entry: var): void {
        if (!entry)
            return;
        if (entry.pin !== undefined) {
            if (entry.file)
                Quickshell.execDetached(["rm", "-f", entry.file]);
            pins.items = pins.items.filter((_, i) => i !== entry.pin);
            return;
        }
        if (pinner.running)
            return;
        pinner.entry = entry;
        if (entry.image) {
            pinner.file = pinDir + "/" + Date.now() + "." + entry.ext;
            pinner.exec(["sh", "-c", 'mkdir -p "${2%/*}" && cliphist decode "$1" > "$2" && echo ok', "sh", entry.id, pinner.file]);
        } else {
            pinner.exec(["cliphist", "decode", entry.id]);
        }
    }

    function prepare(entry: var): void {
        if (refreshing || !entry?.image || entry.file || decoded[entry.id])
            return;
        if (decoder.running) {
            decoder.pending = entry;
            return;
        }
        decoder.entry = entry;
        decoder.exec(["sh", "-c", '[ -s "$2" ] || cliphist decode "$1" > "$2"', "sh", entry.id, previewPath(entry)]);
    }

    function previewPath(entry: var): string {
        return cacheDir + "/" + entry.id + "." + entry.ext;
    }

    function previewFor(entry: var): string {
        if (!entry?.image)
            return "";
        if (entry.file)
            return entry.file;
        return decoded[entry.id] ? previewPath(entry) : "";
    }

    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                root.history = Cliphist.entries(text)
                    .map(entry => entry.image ? Object.assign({ glyph: Icons.image }, entry) : entry);
                root.refreshing = false;
                root.rebuild();
            }
        }
    }

    Process {
        id: decoder
        property var entry: null
        property var pending: null
        onExited: code => {
            if (code === 0 && entry)
                root.decoded = Object.assign({}, root.decoded, { [entry.id]: true });
            const next = pending;
            pending = null;
            if (next)
                root.prepare(next);
        }
    }

    // Through stdin, since a single argument is limited to 128 KiB.
    Process {
        id: copier
        property string text: ""

        function copy(content: string): void {
            text = content;
            stdinEnabled = true;
            exec(["wl-copy"]);
        }

        onStarted: {
            write(text);
            text = "";
            stdinEnabled = false;
        }
    }

    Process {
        id: pinner
        property var entry: null
        property string file: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const entry = pinner.entry;
                if (text.length === 0)
                    return;
                const pin = entry.image
                    ? { name: entry.name, file: pinner.file, ext: entry.ext, image: true, detail: entry.detail }
                    : { name: Format.oneLine(text).trim(), text: text };
                pins.items = pins.items.concat([pin]);
            }
        }
    }

    // Pins keep their own copy, so they outlive cliphist pruning and wipes.
    FileView {
        path: Quickshell.statePath("clipboard-pins.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: pins
            property var items: []
            onItemsChanged: root.rebuild()
        }
    }
}
