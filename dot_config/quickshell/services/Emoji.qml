pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shell.Search
import qs
import "../lib/emoji.mjs" as Data

Singleton {
    id: root

    property int revision: 0

    function load(): void {
        if (file.path === "" && Config.launcher.emojiData !== "")
            file.path = Config.launcher.emojiData;
    }

    function search(query: string, limit: int): var {
        root.revision;
        return searchIndex.rank(query, limit, Usage.scores());
    }

    function copy(entry: var): void {
        Usage.bump(entry.key);
        Quickshell.execDetached(["wl-copy", "--", entry.glyph]);
    }

    function parse(text: string): void {
        searchIndex.clear();
        for (const e of Data.parse(text)) {
            const key = "emoji:" + e.glyph;
            searchIndex.add({ name: e.name, glyph: e.glyph, detail: e.group.toLowerCase(), key: key },
                e.name, [e.subgroup, e.group], key);
        }
        revision++;
    }

    SearchIndex {
        id: searchIndex
    }

    FileView {
        id: file
        onLoaded: root.parse(text())
        onLoadFailed: error => console.warn("emoji: cannot read", path, error)
    }
}
