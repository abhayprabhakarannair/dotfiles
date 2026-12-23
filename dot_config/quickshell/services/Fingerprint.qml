pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Listens for a finger while the screen is locked, beside the password. Without
// a reader or an enrolled finger it stays off.
Singleton {
    id: root

    readonly property int maxMisses: 3

    property bool listening: false
    property bool enrolled: false
    property bool missed: false
    property bool timedOut: false
    property int misses: 0
    property int silent: 0
    readonly property bool exhausted: misses >= maxMisses
    readonly property string status: !enrolled ? ""
        : exhausted ? "fingerprint off, use password"
        : timedOut ? "fingerprint timed out, use password"
        : missed ? "not recognized, try again" : "touch sensor or type password"

    signal recognized()

    function start(): void {
        enrolled = false;
        missed = false;
        timedOut = false;
        misses = 0;
        silent = 0;
        listening = true;
        lister.running = true;
    }

    function stop(): void {
        listening = false;
        timedOut = false;
        retry.stop();
        pam.abort();
    }

    function pause(): void {
        if (!listening)
            return;
        retry.stop();
        pam.abort();
    }

    // Sleep takes the reader away from a waiting PAM session.
    function resume(): void {
        if (!listening)
            return;
        timedOut = false;
        pam.abort();
        if (enrolled)
            retry.restart();
        else
            lister.running = true;
    }

    function listen(): void {
        if (listening && enrolled && !exhausted && !pam.active)
            pam.start();
    }

    Process {
        id: lister
        command: ["sh", "-c", 'command -v fprintd-list >/dev/null && fprintd-list "$(id -un)" 2>/dev/null']
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                root.enrolled = root.listening && /^\s*- #\d+:/m.test(text);
                root.listen();
            }
        }
    }

    PamContext {
        id: pam
        property bool heard: false
        configDirectory: Quickshell.shellPath("pam")
        config: "fingerprint"
        onActiveChanged: if (active) { heard = false; root.timedOut = false; }
        onPamMessage: {
            heard = true;
            if (/timed out/i.test(message)) {
                root.timedOut = true;
                return;
            }
            if (!messageIsError)
                return;
            root.misses++;
            root.missed = true;
            clearMiss.restart();
            if (root.exhausted)
                abort();
        }
        onCompleted: result => {
            if (!root.listening)
                return;
            if (result === PamResult.Success) {
                root.recognized();
                return;
            }
            if (root.timedOut)
                return;
            // Ending without ever asking for a finger means the reader doesn't work.
            root.silent = heard ? 0 : root.silent + 1;
            if (root.silent >= 3)
                root.enrolled = false;
            else
                retry.restart();
        }
    }

    Timer {
        id: retry
        interval: 1000
        onTriggered: root.listen()
    }

    Timer {
        id: clearMiss
        interval: 3000
        onTriggered: root.missed = false
    }
}
