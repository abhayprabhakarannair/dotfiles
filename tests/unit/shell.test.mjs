import assert from "node:assert/strict";
import { globSync, readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../../dot_config/", import.meta.url);
const lib = name => import(new URL(`quickshell/lib/${name}.mjs`, root));
const read = path => readFileSync(new URL(path, root), "utf8");

const format = await lib("format");
const mango = await lib("mango");
const tags = await lib("tags");
const clipboard = await lib("clipboard");
const emoji = await lib("emoji");
const system = await lib("system");
const tray = await lib("tray");

test("format", () => {
    assert.equal(format.oneLine("a\r\n\tb"), "a b");
    assert.equal(format.truncate("abcdef", 4), "abc…");
    assert.equal(format.truncate("abcd", 4), "abcd");
    assert.equal(format.headline({ appName: "", summary: "hi" }), "hi");
    assert.equal(format.headline({ appName: "mail", summary: "hi" }), "mail: hi");
    assert.equal(format.mebibytes(1023), "1023M");
    assert.equal(format.mebibytes(1536), "1.5G");
    assert.equal(format.elapsed(0, new Date(65_000)), "1:05");
    assert.equal(format.elapsed(0, new Date(3_725_000)), "1:02:05");
    assert.equal(format.elapsed(5000, new Date(0)), "0:00");
    assert.equal(format.duration(3 * 3600 + 5 * 60), "3h 05m");
});

test("tray: only entries that open the app itself count", () => {
    const names = ["Discord", "", undefined];
    for (const text of ["Open", " show ", "Restore Window", "Show main window", "Open Discord"])
        assert.equal(tray.opensApp(text, names), true, text);
    for (const text of ["Open log folder", "Show notifications", "Open Settings…", "Reopen", "Opened", "Quit", ""])
        assert.equal(tray.opensApp(text, names), false, text);
});

const report = (active, clients = 0) => JSON.stringify({
    monitors: ["eDP-1", "DP-1"].map((name, i) => ({
        name, active: i === 0, layout_symbol: "S", extra: active,
        tags: [1, 2].map(id => ({ index: id, is_active: i === 0 && id === active, is_urgent: false, client_count: i === 0 ? clients : 0 }))
    }))
});

test("mango: reads monitors", () => {
    const [first] = mango.monitors(report(2, 1), []);
    assert.deepEqual(first, {
        name: "eDP-1", active: true, layout: "S",
        tags: [
            { id: 1, active: false, urgent: false, occupied: true },
            { id: 2, active: true, urgent: false, occupied: true }
        ]
    });
});

test("mango: keeps what didn't change", () => {
    const before = mango.monitors(report(1), []);
    assert.equal(mango.monitors(report(1), before), before);
    const after = mango.monitors(report(2), before);
    assert.notEqual(after[0].tags, before[0].tags);
    assert.equal(after[1].tags, before[1].tags);
});

test("mango: monitor names are matched literally", () => {
    assert.equal(mango.viewTag("HDMI-A-1", 3), "viewcrossmon,3,^HDMI-A-1$");
    assert.equal(mango.viewTag("a.b(c)", 1), "viewcrossmon,1,^a\\.b\\(c\\)$");
});

test("tags", () => {
    const tag = (id, state) => ({ id, active: false, urgent: false, occupied: false, ...state });
    const all = [tag(1, { active: true }), tag(2), tag(3, { occupied: true }), tag(4, { urgent: true })];
    assert.deepEqual(tags.shown(all, [2, 12], 9), [1, 2, 3, 4]);
    assert.deepEqual(tags.shown(all, [], 9), [1, 3, 4]);
    assert.equal(tags.firstHidden([1, 3], 9), 2);
    assert.equal(tags.firstHidden([1, 2], 2), -1);
    assert.equal(tags.neighbour([1, 3, 5], 3), 1);
    assert.equal(tags.neighbour([1, 3, 5], 1), 3);
    assert.equal(tags.neighbour([1], 1), -1);
});

test("clipboard", () => {
    assert.deepEqual(clipboard.entries("7\tone\ttwo\n6\t[[ binary data 72 KiB png 709x734 ]]\n"), [
        { id: "7", name: "one\ttwo" },
        { id: "6", name: "image 709×734", image: true, ext: "png", detail: "72 KiB" }
    ]);
    assert.deepEqual(clipboard.entries(""), []);
});

test("emoji", () => {
    const text = [
        "# group: Travel & Places", "# subgroup: transport-air",
        "1F680 ; fully-qualified # 🚀 E0.6 rocket",
        "2708 ; unqualified # ✈ E0.6 airplane"
    ].join("\n");
    assert.deepEqual(emoji.parse(text), [{ glyph: "🚀", name: "rocket", group: "Travel & Places", subgroup: "transport air" }]);
});

test("system: cpu load between two samples", () => {
    const stat = (user, idle) => `cpu  ${user} 0 0 ${idle} 0 0 0 0 0 0\ncpu0 1 1\ncpu1 1 1\nintr 5`;
    const before = system.cpuSample(stat(100, 100));
    assert.equal(before.cores, 2);
    assert.equal(system.cpuPercent(before, system.cpuSample(stat(125, 175))), 25);
    assert.equal(system.cpuPercent(before, before), 0);
});

test("system: memory", () => {
    assert.deepEqual(system.memory("MemTotal:  2048 kB\nMemFree: 1 kB\nMemAvailable:  512 kB\n"), { total: 2, used: 1.5 });
});

test("system: processes use the last frame, grouped by name", () => {
    const row = (cpu, mem, name) => `  42 root 20 0 1.0g ${mem} 0 S ${cpu} 0.1 0:00.10 ${name}`;
    const text = ["top - 1", row(99, "9.0", "stale"), "top - 2", "PID USER",
        row(10, "100.0", "Web Content"), row(30, "1.5g", "Web Content"), row(20, "5.0", "qs"), row(50, "1.0", "top")].join("\n");
    assert.deepEqual(system.processes(text, 2, 5), [
        { name: "Web Content", count: 2, cpu: 20, mem: 1636 },
        { name: "qs", count: 1, cpu: 10, mem: 5 }
    ]);
    assert.equal(system.processes(text, 2, 1).length, 1);
});

test("mango borders match the shell's palette", () => {
    const theme = JSON.parse(read("quickshell/theme.json"));
    for (const mode of ["dark", "light"]) {
        const conf = Object.fromEntries(read(`mango/themes/${mode}.conf`).trim().split("\n").map(l => l.split("=")));
        const as = colour => "0x" + theme[mode][colour].slice(1) + "ff";
        assert.equal(conf.root_color, as("desktop"), mode);
        assert.equal(conf.border_color, as("border"), mode);
        assert.equal(conf.focus_color, as("accent"), mode);
        assert.equal(conf.urgent_color, as("critical"), mode);
        assert.deepEqual(Object.keys(theme.dark), Object.keys(theme.light));
    }
});

// QML answers undefined for a setting that doesn't exist, so typos stay silent.
test("every setting the shell reads is declared", () => {
    const declared = new Set();
    let group = "";
    for (const line of read("quickshell/Config.qml").split("adapter\n")[1].split("\n")) {
        const [, indent, type, name] = line.match(/^( +)property (\S+) (\w+)/) ?? [];
        if (!name)
            continue;
        if (indent.length === 12)
            group = type === "JsonObject" ? name : "";
        declared.add(indent.length === 12 ? name : group + "." + name);
    }
    assert.ok(declared.has("idle.lock") && declared.has("scale"));
    const files = globSync("**/*.qml", { cwd: new URL("quickshell/", root) });
    assert.ok(files.length > 50);
    for (const file of files)
        for (const [, path] of read("quickshell/" + file).matchAll(/\bConfig\.(?!reload\b|qml\b)(\w+(?:\.\w+)?)/g)) {
            const known = declared.has(path) || (declared.has(path.split(".")[0]) && ["scale", "hooks"].includes(path.split(".")[0]));
            assert.ok(known, `${file}: Config.${path}`);
        }
    const settings = JSON.parse(read("quickshell/config.json"));
    for (const [name, value] of Object.entries(settings))
        for (const key of Object.keys(value))
            assert.ok(declared.has(`${name}.${key}`), `config.json: ${name}.${key}`);
});

test("ghostty and neovim use the shell's palette", () => {
    const theme = JSON.parse(read("quickshell/theme.json"));
    const lua = read("nvim/colors/grey.lua");
    for (const mode of ["dark", "light"]) {
        const ghostty = read(`ghostty/themes/grey-${mode}`);
        const nvim = lua.match(new RegExp(`${mode} = \\{(.*?)\\}`, "s"))[1];
        const palette = theme[mode];
        for (const [key, colour] of [["background", "background"], ["foreground", "foreground"], ["cursor-color", "accent"]])
            assert.ok(ghostty.includes(`\n${key} = ${palette[colour]}`) || ghostty.startsWith(`${key} = ${palette[colour]}`), `${mode} ghostty ${key}`);
        for (const [key, colour] of [["bg", "background"], ["fg", "foreground"], ["line", "hover"], ["border", "border"], ["dim", "muted"], ["error", "critical"], ["warn", "warning"]])
            assert.ok(nvim.includes(` ${key} = "${palette[colour]}"`), `${mode} nvim ${key}`);
    }
});

test("text is readable on every background", () => {
    const luminance = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255)
        .map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
        .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0);
    const contrast = (a, b) => {
        const [low, high] = [luminance(a), luminance(b)].sort((x, y) => x - y);
        return (high + 0.05) / (low + 0.05);
    };
    const lua = read("nvim/colors/grey.lua");
    const theme = JSON.parse(read("quickshell/theme.json"));
    for (const mode of ["dark", "light"]) {
        for (const level of ["fair", "bad"])
            for (const back of ["background", "hover"])
                assert.ok(contrast(theme[mode][level], theme[mode][back]) >= 4.5, `${mode} ${level} on ${back}`);
        const colours = Object.fromEntries([...lua.match(new RegExp(`${mode} = \\{(.*?)\\}`, "s"))[1]
            .matchAll(/(\w+) = "(#\w+)"/g)].map(m => [m[1], m[2]]));
        for (const text of ["dim", "fg", "op", "keyword", "func", "type", "field", "param", "string", "number", "error", "warn", "ok"])
            for (const back of ["bg", "line", "added", "removed"])
                assert.ok(contrast(colours[text], colours[back]) >= 4.5, `${mode} ${text} on ${back}`);
    }
});

const search = await lib("search");
const names = (list, query, limit = 5, boosts = {}) => {
    const index = new search.Index();
    for (const entry of list) {
        const [name, ...words] = [entry].flat();
        index.add(name, name, words, name);
    }
    return index.search(query, limit, boosts);
};

test("search: an empty query keeps the order, boosted entries first", () => {
    assert.deepEqual(names(["C", "A", "B"], ""), ["C", "A", "B"]);
    assert.deepEqual(names(["C", "A", "B"], "  ", 2, { B: 5 }), ["B", "C"]);
    assert.deepEqual(names(["C", "A", "B"], "", 3, { A: 5, B: 5, missing: 9 }), ["A", "B", "C"]);
    assert.deepEqual(names(["A"], "a", 0), []);
    assert.deepEqual(names(["A"], "a", -1), []);
});

test("search: better matches come first", () => {
    assert.deepEqual(names(["profile", "Text fi", "Firefox", "fi"], "fi"), ["fi", "Firefox", "Text fi", "profile"]);
    assert.deepEqual(names(["melting face", "smiling face"], "smiling face"), ["smiling face"]);
    assert.deepEqual(names([["Firefox", "Browser"], "Browser"], "browser"), ["Browser", "Firefox"]);
    assert.equal(names(["Firefox", "FastFetch"], "ff")[0], "FastFetch");
    assert.equal(names(["Vivaldi Stacks", "Visual Studio Code"], "vsc")[0], "Visual Studio Code");
    assert.deepEqual(names(["Firefox", "Files"], "fi", 2, { Files: 40 }), ["Files", "Firefox"]);
});

test("search: every term has to match, in any order", () => {
    assert.deepEqual(names(["Firefox", "Firefox Browser"], "br fi"), ["Firefox Browser"]);
    assert.deepEqual(names([["Firefox", "Browser"]], "fire brow"), ["Firefox"]);
    assert.deepEqual(names(["Firefox"], "ffx"), ["Firefox"]);
    assert.deepEqual(names(["Firefox"], "fire zzz"), []);
});

test("search: operators", () => {
    assert.deepEqual(names(["Fish", "Sci-Fi"], "^FI"), ["Fish"]);
    assert.deepEqual(names(["Firefox", "fxo"], "'fox"), ["Firefox"]);
});

test("search: accents", () => {
    assert.deepEqual(names(["Äpfel"], "äpfel"), ["Äpfel"]);
    assert.deepEqual(names(["Äpfel"], "apfel"), ["Äpfel"]);
});

test("search: forgives one typo when nothing matches well", () => {
    for (const typed of ["fierfox", "firefix", "firrefox", "xirefox", "ifrefox", "firefxo"])
        assert.deepEqual(names(["Files", "Mozilla Firefox"], typed), ["Mozilla Firefox"], typed);
    assert.deepEqual(names(["Firefox"], "xqzv"), []);
    assert.deepEqual(names(["Firefox"], "fxi"), []);
});

test("search: typing letter by letter finds the same as typing at once", () => {
    const list = ["Firefox", "Files", "FastFetch", "fooBar bazQux", "Visual Studio Code", "Äpfel", "'quoted'", "^caret"];
    const index = new search.Index();
    list.forEach(name => index.add(name, name, [], name));
    for (const query of ["firefox", "fi le", "bazq", "vis cod", "'fox", "^fi", "apfel", "fierfox", "'", "^"]) {
        for (let i = 1; i <= query.length; i++)
            index.search(query.slice(0, i), 3, {});
        assert.deepEqual(index.search(query, 3, {}), names(list, query, 3), query);
    }
    index.add("Firewall", "Firewall", [], "");
    assert.ok(index.search("fire", 5, {}).includes("Firewall"));
    index.clear();
    assert.deepEqual(index.search("fire", 5, {}), []);
});
