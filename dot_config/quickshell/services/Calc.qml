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
            qalc.exec(["qalc", "-t", "--", expr]);
        }
    }

    // exec() on a running Process only queues the new command while the old
    // output still arrives, so one query runs at a time and the next waits.
    Process {
        id: qalc
        stdout: StdioCollector {
            onStreamFinished: {
                root.result = text.trim().split("\n").pop() ?? "";
                root.solved = qalc.command[qalc.command.length - 1];
            }
        }
        onExited: debounce.restart()
    }
}
