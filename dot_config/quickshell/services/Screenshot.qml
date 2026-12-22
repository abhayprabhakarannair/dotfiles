pragma Singleton

import Quickshell
import Quickshell.Io
import qs
import "../lib/format.mjs" as Format

Singleton {
    id: root

    // $file is the reserved output path, $2 the focused output, $3 the OCR languages.
    // Scripts print what the notification shows; no output means cancelled or failed.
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
            script: 'g=$(slurp -d) && grim -l 0 -g "$g" - | satty --filename - --output-filename "$file" --copy-command wl-copy --early-exit'
        },
        ocr: {
            done: "Text copied",
            script: 'g=$(slurp -d) && t=$(grim -g "$g" - | tesseract stdin stdout -l "$3" 2>/dev/null) && [ -n "$t" ] '
                + '&& printf %s "$t" | wl-copy && printf %s "$t"'
        },
        pick: {
            done: "Color copied",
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
                    Hooks.run("screenshot", { QS_FILE: output });
            }
        }
    }
}
