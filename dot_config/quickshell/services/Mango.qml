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
    // How many things are showing focusedFloating; it isn't followed for nobody.
    property int floatingViewers: 0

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
    onFloatingViewersChanged: floating.connected = floatingViewers > 0

    component Watch: Socket {
        required property string topic
        path: root.socketPath
        onConnectionStateChanged: {
            if (connected) {
                write("watch " + topic + "\n");
                flush();
            }
        }
    }

    Watch {
        id: outputs
        topic: "all-monitors"
        connected: true
        onConnectionStateChanged: {
            if (connected && root.layouts.length === 0)
                request.createObject(root, { line: "get layouts", answered: reply => root.layouts = reply.layouts });
        }
        parser: SplitParser {
            onRead: line => root.monitors = Protocol.monitors(line, root.monitors)
        }
    }

    Watch {
        id: floating
        topic: "focusing-client"
        parser: SplitParser {
            onRead: line => root.focusedFloating = JSON.parse(line).is_floating === true
        }
    }

    // Mango drops a watcher it can't write to, and a Socket doesn't reconnect by itself.
    Timer {
        interval: 1000
        repeat: true
        running: !outputs.connected || root.floatingViewers > 0 && !floating.connected
        onTriggered: {
            if (!outputs.connected) {
                finder.running = true;
                outputs.connected = true;
            }
            if (root.floatingViewers > 0)
                floating.connected = true;
        }
    }
}
