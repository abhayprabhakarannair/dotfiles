// Totals from /proc/stat; two samples give the load between them.
export function cpuSample(text) {
    const lines = text.split("\n");
    // user nice system idle iowait irq softirq steal
    const fields = lines[0].trim().split(/\s+/).slice(1, 9).map(Number);
    return {
        idle: fields[3] + fields[4],
        total: fields.reduce((a, b) => a + b, 0),
        cores: Math.max(1, lines.filter(line => /^cpu\d/.test(line)).length)
    };
}

export function cpuPercent(before, after) {
    const total = after.total - before.total;
    return total > 0 ? Math.round(100 * (1 - (after.idle - before.idle) / total)) : 0;
}

// Memory from /proc/meminfo, in MiB.
export function memory(text) {
    const field = key => {
        const match = text.match(new RegExp("^" + key + ":\\s+(\\d+)", "m"));
        return match ? parseInt(match[1]) / 1024 : 0;
    };
    const total = field("MemTotal");
    return { total: total, used: total - field("MemAvailable") };
}

// top -e m prints MiB but falls back to a suffix for wide values.
function mebibytes(value) {
    const scale = { k: 1 / 1024, m: 1, g: 1024, t: 1024 * 1024 }[value.slice(-1)];
    return (parseFloat(value) || 0) * (scale || 1);
}

// Processes from `top -b -n 2`, grouped by name, busiest first. The first
// frame averages since boot; only the last is current.
export function processes(text, cores, limit) {
    const lines = text.split("\n");
    let frame = lines.length - 1;
    while (frame >= 0 && !lines[frame].startsWith("top -"))
        frame--;
    const groups = new Map();
    for (const line of lines.slice(frame + 1)) {
        const f = line.trim().split(/\s+/);
        if (!/^\d/.test(f[0]) || f.length < 12)
            continue;
        const name = f.slice(11).join(" ");
        if (name === "top")
            continue;
        const group = groups.get(name) || { name: name, count: 0, cpu: 0, mem: 0 };
        group.count++;
        group.cpu += (parseFloat(f[8]) || 0) / cores;
        group.mem += mebibytes(f[5]);
        groups.set(name, group);
    }
    return [...groups.values()].sort((a, b) => b.cpu - a.cpu || b.mem - a.mem).slice(0, limit);
}
