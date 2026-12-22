pragma Singleton

import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    // 0 until output setup is complete and the recorder is launched.
    property real started: 0
    readonly property bool recording: started > 0
    property string file: ""

    function toggle(kind: string): void {
        if (recording) {
            stop();
            return;
        }
        if (proc.running || selector.running)
            return;
        if (kind === "region") {
            selector.running = true;
        } else if (kind === "screen") {
            const output = Mango.focusedName;
            record(output ? ["-o", output] : []);
        } else {
            console.warn("record: unknown kind", kind);
        }
    }

    function record(args: list<string>): void {
        proc.directory = Config.screenshot.recordingDir;
        const name = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        file = "";
        if (Config.screenshot.recordAudio)
            args.push("--audio=@DEFAULT_MONITOR@");
        proc.exec(["sh", "-c",
            'mkdir -p -- "$1" && file=$(mktemp --suffix=.mp4 -- "$1/$2.XXXXXX") || exit 1; '
            + 'shift 2; printf "file:%s\\n" "${file##*/}"; exec wf-recorder -y "$@" -f "$file"',
            "sh", proc.directory, name, ...args]);
    }

    function failed(detail: string): void {
        Notifs.post("Recording failed", detail, true);
    }

    function stop(): void {
        if (recording)
            proc.signal(2); // SIGINT lets wf-recorder finish the file
    }

    Process {
        id: selector
        // A missing slurp must reach onExited as a command failure.
        command: ["sh", "-c", "exec slurp -d"]
        stdout: StdioCollector { id: geometry }
        stderr: StdioCollector { id: selectorErrors }
        onExited: code => {
            const region = geometry.text.trim();
            if (code === 0 && region) {
                root.record(["-g", region]);
                return;
            }
            // slurp can append this line to a Wayland dispatch error, too.
            const detail = selectorErrors.text.trim();
            const cancelled = "selection cancelled";
            if (code !== 1 || detail !== cancelled)
                root.failed(detail.replace(/\nselection cancelled$/, "").trim() || "Could not select a region");
        }
    }

    Process {
        id: proc
        property string directory: ""
        stdout: SplitParser {
            onRead: line => {
                if (root.recording || !line.startsWith("file:"))
                    return;
                root.file = proc.directory + "/" + line.slice(5);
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
            // Pairs with recordingStarted even on failure, when the file may be missing.
            if (was)
                Hooks.run("recordingStopped", { QS_FILE: root.file, QS_STATUS: code });
            if (code !== 0) {
                if (was)
                    Quickshell.execDetached(["sh", "-c", '[ -s "$1" ] || rm -f -- "$1"', "sh", root.file]);
                root.failed(errors.text.trim().split("\n").pop() ?? "");
            } else if (was) {
                Notifs.post("Recording saved", root.file, false);
            }
        }
    }
}
