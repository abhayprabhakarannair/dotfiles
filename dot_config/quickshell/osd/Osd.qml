import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

PanelWindow {
    id: root

    property var source: Audio
    property bool shown: false

    function show(target: var): void {
        source = target;
        shown = true;
        hideDelay.restart();
    }

    anchors {
        top: true
    }
    margins.top: Theme.gutter
    implicitWidth: Theme.osdWidth
    implicitHeight: box.implicitHeight
    exclusiveZone: 0
    focusable: false
    color: "transparent"
    visible: box.present
    WlrLayershell.namespace: "shell-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    Timer {
        id: hideDelay
        interval: Config.osd.timeout
        onTriggered: {
            if (track.active)
                restart();
            else
                root.shown = false;
        }
    }

    Connections {
        target: Audio
        function onLevelChanged() { root.show(Audio); }
    }

    Connections {
        target: Brightness
        function onLevelChanged() { root.show(Brightness); }
    }

    Card {
        id: box
        width: parent.width
        shown: root.shown
        dy: -4
        padding: 0

        LevelRow {
            id: track
            width: parent.width
            readonly property bool audio: root.source === Audio
            glyph: audio ? Icons.volume(percent, muted) : Icons.brightness(percent)
            levelColor: audio ? Theme.loudness(percent, muted) : Theme.foreground
            percent: root.source.percent
            muted: root.source.muted
            onMoved: value => root.source.setPercent(value)
        }
    }
}
