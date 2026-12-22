pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

PromptWindow {
    id: root

    readonly property string query: input.text
    property string mode: "apps"
    property int selected: 0
    property var armed: null
    property var chosen: null

    readonly property var actions: [
        { name: "Lock", glyph: Icons.lock, keywords: ["screen"], run: Session.lock },
        { name: "Suspend", glyph: Icons.suspend, keywords: ["sleep"], run: Session.suspend },
        { name: "Log out", glyph: Icons.logout, keywords: ["exit", "quit"], confirm: true, run: Session.logout },
        { name: "Reboot", glyph: Icons.reboot, keywords: ["restart"], confirm: true, run: Session.reboot },
        { name: "Power off", glyph: Icons.power, keywords: ["shutdown"], confirm: true, run: Session.powerOff },
        { name: "Screenshot region", glyph: Icons.region, keywords: ["capture", "grab", "snip"], run: () => Screenshot.take("region") },
        { name: "Screenshot screen", glyph: Icons.screenshot, keywords: ["capture", "grab", "full"], run: () => Screenshot.take("screen") },
        { name: "Annotate screenshot", glyph: Icons.annotate, keywords: ["capture", "draw", "edit", "markup"], run: () => Screenshot.take("annotate") },
        { name: "Copy text from screen", glyph: Icons.ocr, keywords: ["ocr", "read", "scan"], run: () => Screenshot.take("ocr") },
        { name: "Pick color", glyph: Icons.picker, keywords: ["colour", "eyedropper", "hex"], run: () => Screenshot.take("pick") },
        { name: "Toggle light/dark", glyph: Icons.night, keywords: ["theme", "dawn", "night", "mode"], run: Appearance.toggle },
        { name: "Set wallpaper", glyph: Icons.wallpaper, keywords: ["background", "image", "choose"], run: Wallpapers.choose },
        { name: "Next wallpaper", glyph: Icons.wallpaper, keywords: ["background", "rotate"], run: Wallpapers.next },
        ...(Recorder.recording ? [
            { name: "Stop recording", glyph: Icons.stop, keywords: ["record", "video", "screencast"], run: Recorder.stop }
        ] : [
            { name: "Record region", glyph: Icons.record, keywords: ["video", "screencast", "capture"], run: () => Recorder.toggle("region") },
            { name: "Record screen", glyph: Icons.record, keywords: ["video", "screencast", "capture", "full"], run: () => Recorder.toggle("screen") }
        ])
    ]

    onActionsChanged: Apps.extra = actions
    Component.onCompleted: Apps.extra = actions

    readonly property var modes: ({
        apps: {
            glyph: Icons.search,
            empty: "",
            rows: q => Apps.search(q, Config.launcher.rows),
            run: entry => Apps.launch(entry)
        },
        windows: {
            glyph: Icons.window,
            empty: "no other windows",
            rows: q => Windows.search(q, Config.launcher.rows),
            run: entry => Windows.focus(entry)
        },
        clipboard: {
            glyph: Icons.clipboard,
            empty: "clipboard history is empty",
            rows: q => Clipboard.search(q, Config.launcher.rows),
            run: entry => Clipboard.copy(entry),
            open: () => Clipboard.refresh()
        },
        calc: {
            glyph: Icons.calculator,
            empty: "",
            none: "no result",
            rows: q => Calc.rows(q),
            run: entry => Calc.copy(entry)
        },
        emoji: {
            glyph: Icons.emoji,
            empty: "",
            rows: q => Emoji.search(q, Config.launcher.rows),
            run: entry => Emoji.copy(entry),
            open: () => Emoji.load()
        },
        dmenu: {
            glyph: Icons.list,
            empty: "nothing to choose from",
            rows: q => Dmenu.search(q, Config.launcher.rows),
            run: entry => Dmenu.answer(entry)
        }
    })
    // "=" in the apps mode switches to the calculator for the rest of the query.
    readonly property bool calcPrefix: mode === "apps" && query.startsWith("=")
    readonly property string activeMode: calcPrefix ? "calc" : mode
    readonly property string activeQuery: calcPrefix ? query.slice(1) : query
    readonly property var results: visible ? modes[activeMode].rows(activeQuery) : []

    Binding {
        target: Calc
        property: "expression"
        value: root.activeMode === "calc" ? root.activeQuery : ""
    }

    Binding {
        target: Windows
        property: "listed"
        value: root.visible && root.mode === "windows"
    }

    Connections {
        target: Dmenu

        function onAbandoned(): void { root.hide(); }
    }

    function dmenu(input: string, address: string, prompt: string): bool {
        runChosen();
        if (!Dmenu.request(input, address, prompt))
            return false;
        show("dmenu");
        return true;
    }

    function show(name: string): void {
        runChosen();
        if (name !== "dmenu")
            Dmenu.cancel();
        mode = name;
        modes[mode].open?.();
        input.text = "";
        selected = 0;
        shown = true;
    }

    function hide(): void {
        shown = false;
    }

    function toggle(name: string): void {
        shown && mode === name ? hide() : show(name);
    }

    function choose(): void {
        const entry = results[selected];
        if (!entry)
            return;
        if (entry.confirm && armed !== entry) {
            armed = entry;
            return;
        }
        chosen = { run: modes[activeMode].run, entry: entry };
        hide();
    }

    function runChosen(): void {
        if (!chosen)
            return;
        const c = chosen;
        chosen = null;
        c.run(c.entry);
    }

    function move(delta: int): void {
        if (results.length === 0) return;
        selected = (selected + delta + results.length) % results.length;
    }

    namespace: "shell-launcher"
    belowBar: true
    onDismissed: hide()
    onVisibleChanged: {
        if (visible)
            return;
        runChosen();
        Dmenu.cancel();
    }
    onSelectedChanged: armed = null
    onQueryChanged: {
        armed = null;
        selected = 0;
    }
    onResultsChanged: {
        armed = null;
        selected = Math.max(0, Math.min(selected, results.length - 1));
        if (results.length === 0)
            selection.row = null;
        Qt.callLater(selection.snap);
    }
    onShownChanged: {
        armed = null;
        if (shown) {
            input.forceActiveFocus();
            Qt.callLater(selection.snap);
        }
    }

    Glide {
        id: selection
        property Item row: null
        to: row?.y ?? 0
        size: Theme.cellHeight
    }

    Rectangle {
        visible: selection.row !== null
        y: selection.start
        width: column.width
        height: selection.end - selection.start
        color: Theme.hover
    }

    Column {
        id: column
        width: parent.width

        PromptInput {
            id: input
            width: parent.width
            height: Theme.cellHeight
            placeholder: root.activeMode === "dmenu" ? (Dmenu.prompt || "choose")
                : root.activeMode === "apps" ? "" : root.activeMode
            focus: true

            onAccepted: root.choose()

            Keys.onEscapePressed: root.hide()
            Keys.onDownPressed: root.move(1)
            Keys.onUpPressed: root.move(-1)
            Keys.onTabPressed: root.move(1)
            Keys.onBacktabPressed: root.move(-1)
            Keys.onPressed: event => {
                if (root.mode === "clipboard" && (event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                    Clipboard.togglePin(root.results[root.selected]);
                    event.accepted = true;
                    return;
                }
                if (!(event.modifiers & Qt.ControlModifier))
                    return;
                event.accepted = true;
                switch (event.key) {
                case Qt.Key_N:
                case Qt.Key_J:
                    root.move(1);
                    break;
                case Qt.Key_P:
                case Qt.Key_K:
                    root.move(-1);
                    break;
                case Qt.Key_C:
                case Qt.Key_G:
                    root.hide();
                    break;
                case Qt.Key_U:
                    input.text = "";
                    break;
                default:
                    event.accepted = false;
                }
            }
        }

        Rule {
            width: parent.width
            visible: root.results.length > 0
        }

        Repeater {
            model: ScriptModel {
                values: root.results
            }

            ResultRow {
                id: row
                required property var modelData
                required property int index

                entry: modelData
                fallback: root.modes[root.activeMode].glyph
                current: index === root.selected
                label: root.armed === modelData ? "enter again to " + modelData.name.toLowerCase() : ""
                onCurrentChanged: if (current) selection.row = row
                Component.onCompleted: if (current) selection.row = row
                width: column.width
                height: Theme.cellHeight
                onEntered: root.selected = index
                onClicked: {
                    root.selected = index;
                    root.choose();
                }
            }
        }

        Label {
            readonly property var spec: root.modes[root.activeMode]
            readonly property string message: root.activeQuery.length > 0 ? (spec.none ?? "no matches") : spec.empty
            visible: root.results.length === 0 && message.length > 0
            height: Theme.cellHeight
            verticalAlignment: Text.AlignVCenter
            text: "  " + message
            color: Theme.muted
        }

        Image {
            readonly property var entry: root.mode === "clipboard" ? root.results[root.selected] ?? null : null
            onEntryChanged: Clipboard.prepare(entry)
            source: Clipboard.previewFor(entry)
            visible: source.toString() !== "" && status === Image.Ready
            width: column.width
            height: Theme.cellHeight * Math.min(6, Config.launcher.rows)
            sourceSize.height: height
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
    }
}
