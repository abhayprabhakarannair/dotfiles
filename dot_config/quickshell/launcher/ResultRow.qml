import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

MouseArea {
    id: root

    required property var entry
    property bool current: false
    property string label: ""

    property string fallback: ""
    readonly property string iconSource: entry.glyph ? "" : Apps.iconFor(entry)
    readonly property string glyph: entry.glyph ?? (iconSource ? "" : fallback)
    readonly property string detail: entry.detail ?? (entry.run ? "action" : entry.genericName ?? "").toLowerCase()

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Theme.inset
            rightMargin: Theme.inset
        }
        spacing: Theme.inset

        Glyph {
            visible: root.glyph.length > 0
            text: root.glyph
            color: Theme.muted
        }

        Icon {
            Layout.preferredWidth: Theme.glyphWidth
            visible: root.iconSource.length > 0
            source: root.iconSource
        }

        Label {
            Layout.fillWidth: true
            text: root.label || Format.oneLine(root.entry.name)
            elide: Text.ElideRight
            color: root.label ? Theme.warning : Theme.foreground
            Behavior on color { Motion {} }
        }

        Label {
            visible: root.detail.length > 0
            text: root.detail
            color: Theme.muted
        }
    }
}
