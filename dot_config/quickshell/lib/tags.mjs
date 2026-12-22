// Tags worth showing: pinned ones and those in use, up to the compositor's count.
export function shown(tags, pinned, count) {
    const ids = new Set(pinned);
    for (const tag of tags)
        if (tag.active || tag.occupied || tag.urgent)
            ids.add(tag.id);
    return [...ids].filter(id => id <= count).sort((a, b) => a - b);
}

export function firstHidden(shownIds, count) {
    for (let id = 1; id <= count; id++)
        if (!shownIds.includes(id))
            return id;
    return -1;
}

// Where to go when tag `id` is dismissed: the one before it, else the first left.
export function neighbour(shownIds, id) {
    const rest = shownIds.filter(other => other !== id);
    return rest.filter(other => other < id).pop() ?? rest[0] ?? -1;
}
