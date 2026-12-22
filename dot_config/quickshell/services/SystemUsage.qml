pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../lib/system.mjs" as Proc

Singleton {
    id: root

    property int cpu: 0
    // Memory in MiB.
    property real memUsed: 0
    property real memTotal: 0
    readonly property int memPercent: memTotal > 0 ? Math.round(memUsed / memTotal * 100) : 0
    readonly property bool busy: cpu >= Config.system.critical || memPercent >= Config.system.critical
    property var processes: []
    property var lastStat: null

    function sampleProcesses(): void {
        if (!sampler.running)
            sampler.running = true;
    }

    function readStat(text: string): void {
        const sample = Proc.cpuSample(text);
        if (lastStat)
            cpu = Proc.cpuPercent(lastStat, sample);
        lastStat = sample;
    }

    function readMeminfo(text: string): void {
        const memory = Proc.memory(text);
        memTotal = memory.total;
        memUsed = memory.used;
    }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: root.readStat(text())
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: root.readMeminfo(text())
    }

    Timer {
        interval: Config.system.interval
        running: true
        repeat: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
        }
    }

    Process {
        id: sampler
        command: ["top", "-b", "-n", "2", "-d", "0.5", "-o", "%CPU", "-e", "m", "-w", "512"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: root.processes = Proc.processes(text, root.lastStat?.cores ?? 1, Config.system.processCount)
        }
    }
}
