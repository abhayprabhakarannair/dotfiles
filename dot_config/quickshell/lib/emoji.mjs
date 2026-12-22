// Unicode's emoji-test.txt.
export function parse(text) {
    const entries = [];
    let group = "";
    let subgroup = "";
    for (const line of text.split("\n")) {
        if (line.startsWith("# group: ")) {
            group = line.slice(9).trim();
        } else if (line.startsWith("# subgroup: ")) {
            subgroup = line.slice(12).trim();
        } else {
            const match = line.match(/;\s*fully-qualified\s*#\s*(\S+)\s+E\d+\.\d+\s+(.+)$/);
            if (match)
                entries.push({ glyph: match[1], name: match[2], group: group, subgroup: subgroup.replace(/-/g, " ") });
        }
    }
    return entries;
}
