pragma Singleton

import Quickshell
import Quickshell.Io
import qs
import "../lib/format.mjs" as Format

Singleton {
    id: root

    // $file is the reserved output path, $2 the focused output, $3 the OCR languages.
    // Scripts print what the notification shows.
    readonly property var kinds: ({
        region: {
            saves: true,
            done: "Screenshot copied",
            script: 'g=$(slurp -d) && grim -g "$g" "$file" && wl-copy < "$file" && printf %s "$file"'
        },
        screen: {
            saves: true,
            done: "Screenshot copied",
            script: 'grim ${2:+-o "$2"} "$file" && wl-copy < "$file" && printf %s "$file"'
        },
        annotate: {
            saves: true,
            detached: true,
            // Outlives the shell, so it reports its own failures.
            script: 'report() { notify-send --app-name=shell --urgency=critical -- "Screenshot failed" "$1"; }; '
                + 'g=$(slurp -d 2>&1) || { [ "$g" = "selection cancelled" ] || report "Could not select a region"; exit 1; }; '
                + 'grim -l 0 -g "$g" - | satty --filename - --output-filename "$file" --copy-command wl-copy --early-exit '
                + '|| report "Could not open the editor"'
        },
        ocr: {
            done: "Text copied",
            script: 'g=$(slurp -d) && t=$(grim -g "$g" - | tesseract stdin stdout -l "$3") '
                + '&& { [ -n "$t" ] || { echo "No text found" >&2; false; }; } && printf %s "$t" | wl-copy && printf %s "$t"'
        },
        pick: {
            done: "Color copied",
            cancelled: 2, // hyprpicker's exit code for Escape
            script: 'hyprpicker -a -f hex'
        }
    })
    property string current: ""

    function take(kind: string): void {
        const spec = kinds[kind];
        if (!spec) {
            console.warn("screenshot: unknown kind", kind);
            return;
        }
        const path = Config.screenshot.dir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        const reserve = 'mkdir -p "${1%/*}" && file=$(mktemp --suffix=.png -- "$1.XXXXXX") || exit 1; '
            + 'trap \'[ -s "$file" ] || rm -f -- "$file"\' EXIT; ';
        const command = ["sh", "-c", (spec.saves ? reserve : "") + spec.script,
            "sh", path, Mango.focusedName, Config.screenshot.ocrLanguages.join("+")];
        if (spec.detached) {
            Quickshell.execDetached(command);
            return;
        }
        if (shot.running)
            return;
        current = kind;
        shot.exec(command);
    }

    Process {
        id: shot
        stdout: StdioCollector {
            onStreamFinished: {
                const output = text.trim();
                if (output.length === 0)
                    return;
                const spec = root.kinds[root.current];
                Notifs.post(spec.done, Format.truncate(Format.oneLine(output), 200), false);
                if (spec.saves)
                    Hooks.run("screenshot", { QS_FILE: text });
            }
        }
        stderr: StdioCollector { id: errors }
        onExited: code => {
            const detail = errors.text.trim();
            if (code === 0 || code === root.kinds[root.current].cancelled || detail === "selection cancelled")
                return;
            // slurp can append its cancel line to a Wayland dispatch error, too.
            Notifs.post("Screenshot failed",
                detail.replace(/\nselection cancelled$/, "").split("\n").pop() || "Could not take the screenshot", true);
        }
    }
}
