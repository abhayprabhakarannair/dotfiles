pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/mango.mjs" as Protocol

Singleton {
    id: root

    property string socketPath: Quickshell.env("MANGO_INSTANCE_SIGNATURE") ?? ""

    property var monitors: []
    readonly property string focusedName: monitors.find(m => m.active)?.name ?? ""
    readonly property int tagCount: Math.max(0, ...monitors.map(m => m.tags.length))
    property var layouts: []
    property bool focusedFloating: false

    function monitorFor(name: string): var {
        return monitors.find(m => m.name === name) ?? null;
    }

    function selectTag(monitorName: string, tagId: int): void {
        dispatch(Protocol.viewTag(monitorName, tagId));
    }

    function setLayout(name: string): void {
        dispatch("setlayout," + name);
    }

    function setScreensPowered(on: bool): void {
        for (const m of monitors)
            dispatch((on ? "wakeup_monitor," : "sleep_monitor,") + m.name);
    }

    function quit(): void {
        dispatch("quit");
    }

    function dispatch(call: string): void {
        request.createObject(root, { line: "dispatch " + call });
    }

    // One command and its answer; Mango takes one per connection.
    Component {
        id: request

        Socket {
            id: call

            required property string line
            property var answered: null

            path: root.socketPath
            connected: true
            onConnectionStateChanged: {
                if (call.connected) {
                    write(call.line + "\n");
                    flush();
                } else {
                    destroy();
                }
            }
            parser: SplitParser {
                onRead: text => {
                    call.connected = false;
                    const reply = JSON.parse(text);
                    if (reply.error)
                        console.warn("mango:", call.line, "failed:", reply.error);
                    else
                        call.answered?.(reply);
                }
            }
        }
    }

    // Mango names its socket mango-<pid>.sock; skip sockets left by dead instances.
    Process {
        id: finder
        command: ["sh", "-c", 'for s in "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/mango-*.sock; do '
            + 'pid=${s##*/mango-}; pid=${pid%.sock}; '
            + '[ -S "$s" ] && [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = mango ] && echo "$s" && exit; '
            + 'done']
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.trim();
                if (found.length > 0)
                    root.socketPath = found;
            }
        }
    }

    Component.onCompleted: if (socketPath.length === 0) finder.running = true

    Socket {
        path: root.socketPath
        connected: true
        onConnectionStateChanged: {
            if (connected) {
                write("watch all-monitors\n");
                flush();
                if (root.layouts.length === 0)
                    request.createObject(root, { line: "get layouts", answered: reply => root.layouts = reply.layouts });
            }
        }
        onError: if (!connected) finder.running = true
        parser: SplitParser {
            onRead: line => root.monitors = Protocol.monitors(line, root.monitors)
        }
    }

    Socket {
        path: root.socketPath
        connected: true
        onConnectionStateChanged: {
            if (connected) {
                write("watch focusing-client\n");
                flush();
            }
        }
        parser: SplitParser {
            onRead: line => root.focusedFloating = JSON.parse(line).is_floating === true
        }
    }
}
