import QtQuick
import QtQuick.Layouts
import qs

RowLayout {
    id: root

    property string glyph: ""
    property alias levelColor: slider.level
    property alias percent: slider.percent
    property alias muted: slider.muted
    readonly property alias active: slider.active

    signal moved(real value)

    implicitHeight: Theme.cellHeight
    spacing: Theme.inset

    Glyph {
        Layout.leftMargin: Theme.inset
        text: root.glyph
        color: slider.fill
    }

    Slider {
        id: slider
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.cellHeight
        onMoved: value => root.moved(value)
    }

    Label {
        Layout.rightMargin: Theme.inset
        Layout.preferredWidth: Theme.columns(5)
        horizontalAlignment: Text.AlignRight
        text: root.muted ? "mute" : Math.round(root.percent) + "%"
        color: root.muted ? Theme.muted : Theme.foreground
    }
}
