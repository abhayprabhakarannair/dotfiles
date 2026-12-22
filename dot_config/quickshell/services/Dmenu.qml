pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/search.mjs" as Search

Singleton {
    id: root

    readonly property var index: new Search.Index()

    property string prompt: ""
    property Socket response: null
    property int revision: 0

    signal abandoned()

    function request(input: string, address: string, label: string): bool {
        const peer = responseSocket.createObject(root, { path: address });
        peer.connected = true;
        // A fresh local listener connects synchronously. Acknowledge only an
        // established connection, so the caller can accept without blocking.
        if (!peer.connected) {
            peer.destroy();
            return false;
        }
        cancel();
        response = peer;
        prompt = label;
        index.clear();
        revision++;
        file.path = "";
        file.path = input;
        return true;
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
        const peer = response;
        if (!peer)
            return;
        response = null;
        if (text !== "") {
            peer.write(text);
            peer.flush();
        }
        peer.connected = false;
    }

    Component {
        id: responseSocket

        Socket {
            id: peer

            onConnectionStateChanged: {
                if (connected)
                    return;
                if (root.response === peer) {
                    root.response = null;
                    root.abandoned();
                }
                peer.destroy();
            }
        }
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
