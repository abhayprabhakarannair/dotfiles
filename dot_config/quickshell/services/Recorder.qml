pragma Singleton

import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    // Set once wf-recorder runs; 0 while idle or picking a region.
    property real started: 0
    readonly property bool recording: started > 0
    property string file: ""

    function toggle(kind: string): void {
        if (recording) {
            stop();
            return;
        }
        if (proc.running)
            return;
        if (kind !== "region" && kind !== "screen") {
            console.warn("record: unknown kind", kind);
            return;
        }
        file = Config.screenshot.recordingDir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss") + ".mp4";
        const select = kind === "region" ? 'g=$(slurp -d) || exit 1; set -- "$@" -g "$g"; '
            : 'set -- "$@" ${2:+-o "$2"}; ';
        const audio = Config.screenshot.recordAudio ? 'set -- "$@" --audio=@DEFAULT_MONITOR@; ' : "";
        proc.exec(["sh", "-c", 'mkdir -p "${1%/*}" && f=$1 && ' + select + audio
            + 'shift 2; echo started; exec wf-recorder -y "$@" -f "$f"', "sh", file, Mango.focusedName]);
    }

    function stop(): void {
        if (recording)
            proc.signal(2); // SIGINT lets wf-recorder finish the file
    }

    Process {
        id: proc
        stdout: SplitParser {
            onRead: line => {
                if (line !== "started")
                    return;
                root.started = Date.now();
                Hooks.run("recordingStarted", { QS_FILE: root.file });
            }
        }
        stderr: StdioCollector {
            id: errors
        }
        onExited: code => {
            const was = root.recording;
            root.started = 0;
            if (!was)
                return;
            if (code === 0) {
                Notifs.post("Recording saved", root.file, false);
                Hooks.run("recordingStopped", { QS_FILE: root.file });
            } else {
                console.warn("record: wf-recorder exited with", code, errors.text);
                Notifs.post("Recording failed", errors.text.trim().split("\n").pop() ?? "", true);
            }
        }
    }
}
