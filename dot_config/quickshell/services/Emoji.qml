pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shell.Search
import qs

Singleton {
    id: root

    property int revision: 0

    function load(): void {
        if (file.path === "" && Config.emojiData !== "")
            file.path = Config.emojiData;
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
        let group = "";
        let subgroup = "";
        for (const line of text.split("\n")) {
            if (line.startsWith("# group: ")) {
                group = line.slice(9).trim();
                continue;
            }
            if (line.startsWith("# subgroup: ")) {
                subgroup = line.slice(12).trim();
                continue;
            }
            const match = line.match(/;\s*fully-qualified\s*#\s*(\S+)\s+E\d+\.\d+\s+(.+)$/);
            if (!match)
                continue;
            const entry = { name: match[2], glyph: match[1], detail: group.toLowerCase(), key: "emoji:" + match[1] };
            searchIndex.add(entry, entry.name, [subgroup.replace(/-/g, " "), group], entry.key);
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
