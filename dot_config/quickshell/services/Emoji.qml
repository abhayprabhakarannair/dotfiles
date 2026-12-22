pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/search.mjs" as Search
import "../lib/emoji.mjs" as Data

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property int revision: 0
    property bool failed: false

    function load(): void {
        const retry = failed;
        failed = false;
        if (file.path !== Config.launcher.emojiData) {
            parse("");
            file.path = Config.launcher.emojiData;
        } else if (retry) {
            file.reload();
        }
    }

    function search(query: string, limit: int): var {
        root.revision;
        return index.search(query, limit, Usage.scores());
    }

    function copy(entry: var): void {
        Usage.bump(entry.key);
        Quickshell.execDetached(["wl-copy", "--", entry.glyph]);
    }

    function parse(text: string): void {
        index.clear();
        for (const e of Data.parse(text)) {
            const key = "emoji:" + e.glyph;
            index.add({ name: e.name, glyph: e.glyph, detail: e.group.toLowerCase(), key: key },
                e.name, [e.subgroup, e.group], key);
        }
        revision++;
    }

    FileView {
        id: file
        onLoaded: root.parse(text())
        onLoadFailed: error => {
            root.failed = true;
            console.warn("emoji: cannot read", path, error);
        }
    }
}
