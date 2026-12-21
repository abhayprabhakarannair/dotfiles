pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shell.Search
import qs

Singleton {
    id: root

    property int revision: 0
    property var history: []
    property var decoded: ({})
    readonly property string cacheDir: Quickshell.cachePath("clipboard")
    readonly property string pinDir: Quickshell.statePath("pins")

    SearchIndex {
        id: searchIndex
    }

    function refresh(): void {
        decoded = {};
        lister.exec(["sh", "-c", 'rm -rf "$1" && mkdir -p "$1" && cliphist list', "sh", cacheDir]);
    }

    function search(query: string, limit: int): var {
        root.revision;
        const boosts = {};
        for (let i = 0; i < pins.items.length; i++)
            boosts["pin:" + i] = 1000;
        return searchIndex.rank(query, limit, boosts);
    }

    // cliphist shows images as "[[ binary data 72 KiB png 709x734 ]]".
    function entryFor(line: string): var {
        const tab = line.indexOf("\t");
        const entry = { id: line.slice(0, tab), name: line.slice(tab + 1) };
        const image = entry.name.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
        if (image) {
            entry.image = true;
            entry.ext = image[2];
            entry.name = "image " + image[3] + "×" + image[4];
            entry.detail = image[1];
            entry.glyph = Icons.image;
        }
        return entry;
    }

    function rebuild(): void {
        searchIndex.clear();
        pins.items.forEach((pin, i) => {
            const entry = Object.assign({ pin: i, glyph: Icons.pin }, pin);
            searchIndex.add(entry, entry.name, [], "pin:" + i);
        });
        for (const entry of history)
            searchIndex.add(entry, entry.name, [], "");
        revision++;
    }

    function copy(entry: var): void {
        if (entry.pin === undefined)
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", entry.id]);
        else if (entry.file)
            Quickshell.execDetached(["sh", "-c", 'wl-copy -t "image/$2" < "$1"', "sh", entry.file, entry.ext]);
        else
            Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", entry.text]);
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
        if (!entry?.image || entry.file || decoded[entry.id])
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
                root.history = text.split("\n").filter(line => line.length > 0).map(line => root.entryFor(line));
                root.rebuild();
            }
        }
    }

    Process {
        id: decoder
        property var entry: null
        property var pending: null
        onExited: code => {
            if (code === 0)
                root.decoded = Object.assign({}, root.decoded, { [entry.id]: true });
            const next = pending;
            pending = null;
            if (next)
                root.prepare(next);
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
