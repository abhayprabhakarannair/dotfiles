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
        file = Config.screenshot.recordingDir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss") + ".mp4";
        if (Config.screenshot.recordAudio)
            args.push("--audio=@DEFAULT_MONITOR@");
        proc.exec(["sh", "-c",
            'mkdir -p "${1%/*}" || exit 1; file=$1; shift; echo started; exec wf-recorder -y "$@" -f "$file"',
            "sh", file, ...args]);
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
            if (code !== 0) {
                root.failed(errors.text.trim().split("\n").pop() ?? "");
            } else if (was) {
                Notifs.post("Recording saved", root.file, false);
                Hooks.run("recordingStopped", { QS_FILE: root.file });
            }
        }
    }
}
