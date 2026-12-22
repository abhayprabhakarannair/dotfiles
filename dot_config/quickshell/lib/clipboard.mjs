// A line of `cliphist list`; images look like "12\t[[ binary data 72 KiB png 709x734 ]]".
export function entry(line) {
    const tab = line.indexOf("\t");
    const id = line.slice(0, tab);
    const name = line.slice(tab + 1);
    const image = name.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
    if (!image)
        return { id: id, name: name };
    return { id: id, name: "image " + image[3] + "×" + image[4], image: true, ext: image[2], detail: image[1] };
}

export function entries(text) {
    return text.split("\n").filter(line => line.length > 0).map(entry);
}
