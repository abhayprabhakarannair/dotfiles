pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property string expression: ""
    // The expression the result belongs to, so a stale answer is never offered.
    property string solved: ""
    property string result: ""

    onExpressionChanged: debounce.restart()

    function rows(query: string): var {
        const expr = query.trim();
        if (expr.length === 0 || expr !== solved || result.length === 0)
            return [];
        return [{ name: result, glyph: Icons.calculator, detail: "copy", key: "calc" }];
    }

    function copy(entry: var): void {
        Quickshell.execDetached(["wl-copy", "--", entry.name]);
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: {
            const expr = root.expression.trim();
            if (expr.length === 0 || expr === root.solved || qalc.running)
                return;
            qalc.exec(["qalc", "-m", "2000", "-t", "--", expr]);
        }
    }

    // exec() on a running Process only queues the new command while the old
    // output still arrives, so one query runs at a time and the next waits.
    Process {
        id: qalc
        stdout: StdioCollector {
            onStreamFinished: {
                const answer = text.trim().split("\n").pop() ?? "";
                // What qalc prints when it runs out of time.
                root.result = answer === "aborted" ? "" : answer;
                root.solved = qalc.command[qalc.command.length - 1];
            }
        }
        onExited: debounce.restart()
    }
}
