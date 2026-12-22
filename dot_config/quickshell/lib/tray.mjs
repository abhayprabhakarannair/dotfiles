// Whether a tray menu entry opens the app itself ("Open", "Show window", "Open Discord")
// rather than something in it ("Open log folder"). `names` are what the app calls itself.
export function opensApp(text, names) {
    const found = text.trim().toLowerCase().match(/^(?:open|show|restore)(?:\s+(.+))?$/);
    if (!found)
        return false;
    const what = found[1];
    return !what || /^(?:the )?(?:main )?(?:window|app)$/.test(what)
        || names.some(name => name && name.trim().toLowerCase() === what);
}
