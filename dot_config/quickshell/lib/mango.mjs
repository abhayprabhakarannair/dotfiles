function toMonitor(m) {
    return {
        name: m.name,
        active: m.active,
        layout: m.layout_symbol,
        tags: m.tags.map(t => ({
            id: t.index,
            active: t.is_active,
            urgent: t.is_urgent,
            occupied: t.client_count > 0
        }))
    };
}

// Returns `previous` itself when nothing changed, and keeps each unchanged
// tags array, so bindings on them don't re-run.
export function monitors(line, previous) {
    const next = JSON.parse(line).monitors.map(toMonitor);
    if (JSON.stringify(next) === JSON.stringify(previous))
        return previous;
    for (const m of next) {
        const old = previous.find(p => p.name === m.name);
        if (old && JSON.stringify(old.tags) === JSON.stringify(m.tags))
            m.tags = old.tags;
    }
    return next;
}

// Mango matches monitor names as regular expressions.
export function viewTag(monitorName, id) {
    return "viewcrossmon," + id + ",^" + monitorName.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "$";
}
