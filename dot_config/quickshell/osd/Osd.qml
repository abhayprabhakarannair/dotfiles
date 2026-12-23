import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

PanelWindow {
    id: root

    property var source: Audio
    property bool mic: false
    property bool shown: false

    function show(target: var, isMic: bool): void {
        source = target;
        mic = isMic;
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
        function onLevelChanged() { root.show(Audio, false); }
        function onMicChanged() { root.show(Audio, true); }
    }

    Connections {
        target: Brightness
        function onLevelChanged() { root.show(Brightness, false); }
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
            readonly property bool isMic: audio && root.mic
            glyph: isMic ? (muted ? Icons.microphoneOff : Icons.microphone)
                : audio ? Icons.volume(percent, muted) : Icons.brightness(percent)
            levelColor: audio ? Theme.loudness(percent, muted) : Theme.foreground
            percent: isMic ? Audio.micPercent : root.source.percent
            muted: isMic ? Audio.micMuted : root.source.muted
            onMoved: value => isMic ? Audio.setNodePercent(Audio.source, value) : root.source.setPercent(value)
        }
    }
}
