pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool inhibitSleep: false
    property bool lockedHint: false
    property string session: ""
    // Whether logind has told us what an earlier shell left behind.
    property bool hintRead: false

    readonly property string service: "org.freedesktop.login1"
    readonly property string path: "/org/freedesktop/login1"

    signal prepareForSleep(start: bool)
    signal lockRequested()
    signal unlockRequested()

    function suspend(): void { power("suspend"); }
    function reboot(): void { power("reboot"); }
    function powerOff(): void { power("poweroff"); }

    function power(action: string): void {
        Quickshell.execDetached(["systemctl", action]);
    }

    function handle(line: string): void {
        const found = line.match(/^(\S+): org\.freedesktop\.login1\.(Manager\.PrepareForSleep|Session\.Lock|Session\.Unlock) \((\w*)/);
        if (!found)
            return;
        if (found[2] === "Manager.PrepareForSleep")
            root.prepareForSleep(found[3] === "true");
        else if (found[1] === root.session)
            found[2] === "Session.Lock" ? root.lockRequested() : root.unlockRequested();
    }

    function sendHint(): void {
        if (!hintRead || hint.running || (hint.sentSession === session && hint.sent === lockedHint))
            return;
        hint.targetSession = session;
        hint.targetLocked = lockedHint;
        hint.exec(["busctl", "--system", "call", service, session, service + ".Session", "SetLockedHint", "b", String(lockedHint)]);
    }

    onInhibitSleepChanged: inhibitor.running = inhibitSleep
    onLockedHintChanged: sendHint()
    onSessionChanged: hintReader.running = true
    onHintReadChanged: sendHint()

    Process {
        id: monitor
        command: ["gdbus", "monitor", "--system", "--dest", root.service]
        running: true
        stdout: SplitParser {
            onRead: line => root.handle(line)
        }
    }

    Process {
        id: finder
        command: ["busctl", "--system", "--json=short", "call", root.service, root.path, root.service + ".Manager", "GetSession", "s", "auto"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: if (text !== "") root.session = JSON.parse(text).data[0]
        }
    }

    // Mango stays locked when the shell crashes, so its replacement has to lock again.
    Process {
        id: hintReader
        command: ["busctl", "--system", "--json=short", "get-property", root.service, root.session, root.service + ".Session", "LockedHint"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "")
                    return;
                if (JSON.parse(text).data)
                    root.lockRequested();
                root.hintRead = true;
            }
        }
    }

    // cat ends when the shell does, even in a crash, so sleep is never held for nobody.
    Process {
        id: inhibitor
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=quickshell", "--why=Lock the screen before sleep", "cat"]
        stdinEnabled: true
    }

    Process {
        id: hint
        property string targetSession: ""
        property bool targetLocked: false
        property string sentSession: ""
        property bool sent: false
        onExited: code => {
            if (code === 0) {
                sentSession = targetSession;
                sent = targetLocked;
                root.sendHint();
            } else {
                // A missing reply does not mean logind left the hint unchanged.
                sentSession = "";
                hintRetry.restart();
            }
        }
    }

    Timer {
        id: hintRetry
        interval: 1000
        onTriggered: root.sendHint()
    }

    Timer {
        interval: 1000
        repeat: true
        running: !monitor.running || !root.hintRead || inhibitor.running !== root.inhibitSleep
        onTriggered: {
            monitor.running = true;
            if (root.session === "")
                finder.running = true;
            else if (!root.hintRead)
                hintReader.running = true;
            inhibitor.running = root.inhibitSleep;
        }
    }
}
