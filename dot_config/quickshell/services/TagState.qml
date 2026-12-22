pragma Singleton

import Quickshell
import Quickshell.Io
import "../lib/tags.mjs" as Tags

Singleton {
    function shown(monitorName: string): var {
        return Tags.shown(Mango.monitorFor(monitorName)?.tags ?? [], adapter.pinned, Mango.tagCount);
    }

    function add(monitorName: string): void {
        const id = Tags.firstHidden(shown(monitorName), Mango.tagCount);
        if (id === -1)
            return;
        adapter.pinned = adapter.pinned.concat([id]).sort((a, b) => a - b);
        Mango.selectTag(monitorName, id);
    }

    function dismiss(monitorName: string, id: int): void {
        const tag = Mango.monitorFor(monitorName)?.tags.find(t => t.id === id);
        if (tag?.occupied)
            return;
        const next = Tags.neighbour(shown(monitorName), id);
        adapter.pinned = adapter.pinned.filter(p => p !== id);
        if (tag?.active && next !== -1)
            Mango.selectTag(monitorName, next);
    }

    FileView {
        path: Quickshell.statePath("tags.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: adapter
            property list<int> pinned: []
        }
    }
}
