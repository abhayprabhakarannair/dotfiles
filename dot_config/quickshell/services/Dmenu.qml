pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/search.mjs" as Search

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property string prompt: ""
    // Fifo `qs-dmenu` waits on: the picked line, or closed empty when cancelled.
    property string out: ""
    property int revision: 0

    function request(input: string, output: string, label: string): void {
        cancel();
        prompt = label;
        out = output;
        index.clear();
        revision++;
        file.path = "";
        file.path = input;
    }

    function search(query: string, limit: int): var {
        root.revision;
        return index.search(query, limit, {});
    }

    function answer(entry: var): void {
        reply(entry.name + "\n");
    }

    function cancel(): void {
        reply("");
    }

    function reply(text: string): void {
        if (out === "")
            return;
        // The CLI is blocked reading the fifo; the timeout covers a CLI that died.
        Quickshell.execDetached(["timeout", "5", "sh", "-c", 'printf %s "$1" > "$2"', "sh", text, out]);
        out = "";
    }

    FileView {
        id: file
        onLoaded: {
            for (const line of text().split("\n"))
                if (line.length > 0)
                    root.index.add({ name: line }, line, [], "");
            root.revision++;
        }
    }
}
