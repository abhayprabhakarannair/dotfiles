pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import OMDE.Search
import qs

Singleton {
    id: root

    property string prompt: ""
    // Fifo `omde dmenu` waits on: the picked line, or closed empty when cancelled.
    property string out: ""
    property int revision: 0

    function request(input: string, output: string, label: string): void {
        cancel();
        prompt = label;
        out = output;
        searchIndex.clear();
        revision++;
        file.path = "";
        file.path = input;
    }

    function search(query: string, limit: int): var {
        root.revision;
        return searchIndex.rank(query, limit, {});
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

    SearchIndex {
        id: searchIndex
    }

    FileView {
        id: file
        onLoaded: {
            for (const line of text().split("\n"))
                if (line.length > 0)
                    searchIndex.add({ name: line }, line, [], "");
            root.revision++;
        }
    }
}
