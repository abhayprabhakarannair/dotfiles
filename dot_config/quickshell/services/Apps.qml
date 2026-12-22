pragma Singleton

import QtQuick
import Quickshell
import qs
import "../lib/search.mjs" as Search

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property var extra: []
    onExtraChanged: rebuild()

    property bool ready: false
    property int revision: 0

    function keyFor(entry: var): string {
        return entry.id ?? ("action:" + entry.name);
    }

    function rebuild(): void {
        ready = false;
        index.clear();
        const apps = DesktopEntries.applications.values
            .filter(app => !app.noDisplay)
            .sort((a, b) => a.name.localeCompare(b.name));
        for (const app of apps) {
            const words = [app.genericName, ...app.keywords, app.id].filter(Boolean);
            index.add(app, app.name, words, root.keyFor(app));
        }
        for (const entry of root.extra) {
            index.add(entry, entry.name, entry.keywords ?? [], root.keyFor(entry));
        }
        ready = true;
        revision++;
    }

    Component.onCompleted: rebuild()

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root.rebuild(); }
    }

    function search(query: string, limit: int): var {
        // The mutable index does not itself invalidate QML search bindings.
        root.revision;
        return index.search(query, limit, Usage.scores());
    }

    function launch(app: var): void {
        Usage.bump(root.keyFor(app));
        if (app.run) {
            app.run();
            return;
        }
        if (!app.runInTerminal) {
            app.execute();
            return;
        }
        Quickshell.execDetached({
            command: Config.launcher.terminal.concat(app.command),
            workingDirectory: app.workingDirectory
        });
    }

    function forAppId(appId: string): DesktopEntry {
        return root.ready && appId ? DesktopEntries.heuristicLookup(appId) : null;
    }

    function iconFor(app: var): string {
        return app?.icon ? Quickshell.iconPath(app.icon, true) : "";
    }
}
