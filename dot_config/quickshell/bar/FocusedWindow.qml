import Quickshell.Wayland
import qs
import qs.components
import "../lib/format.mjs" as Format

Segment {
    readonly property Toplevel window: ToplevelManager.activeToplevel
    readonly property string title: Format.oneLine(window?.title || window?.appId || "")

    visible: title.length > 0
    text: Format.truncate(title, 40)
    textColor: Theme.muted
    tooltip: title.length > 40 ? [{ text: Format.truncate(title, 100) }] : []
}
