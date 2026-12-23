pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import "../lib/search.mjs" as Search
import "../lib/format.mjs" as Format

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property int revision: 0

    property var recent: []
    readonly property var ordered: {
        const all = ToplevelManager.toplevels.values;
        return recent.filter(t => all.includes(t)).concat(all.filter(t => !recent.includes(t)));
    }
    // Titles change all the time, so they are only indexed while the launcher lists windows.
    property bool listed: false
    readonly property var signature: listed ? ordered.map(t => t.title + "\u0000" + t.appId) : []

    function rebuild(): void {
        if (!listed)
            return;
        index.clear();
        const active = ToplevelManager.activeToplevel;
        for (const toplevel of root.ordered) {
            if (toplevel === active)
                continue;
            const app = Apps.forAppId(toplevel.appId);
            const row = {
                name: Format.oneLine(toplevel.title) || app?.name || toplevel.appId,
                icon: app?.icon ?? "",
                detail: app?.name ?? toplevel.appId,
                toplevel: toplevel
            };
            index.add(row, row.name, [row.detail, toplevel.appId].filter(Boolean), "");
        }
        root.revision++;
    }

    onSignatureChanged: rebuild()

    function search(query: string, limit: int): var {
        root.revision;
        return index.search(query, limit, {});
    }

    function focus(row: var): void {
        row.toplevel.activate();
    }

    function focusOrLaunch(appId: string, command: string): void {
        const needle = appId.toLowerCase();
        const match = root.ordered.find(t => t.appId.toLowerCase() === needle)
            ?? root.ordered.find(t => t.appId.toLowerCase().includes(needle));
        if (match) {
            match.activate();
            return;
        }
        const app = Apps.forAppId(appId);
        if (app)
            app.execute();
        else
            Quickshell.execDetached([command]);
    }

    Connections {
        target: Apps
        function onReadyChanged() { if (Apps.ready) root.rebuild(); }
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const active = ToplevelManager.activeToplevel;
            if (active)
                root.recent = [active].concat(root.ordered.filter(t => t !== active));
            else
                root.rebuild();
        }
    }
}
