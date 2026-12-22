pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs
import qs.components
import qs.services

Menu {
    id: root

    component DeviceRow: MenuRow {
        required property PwNode modelData
        Layout.fillWidth: true
        mark: MenuRow.Radio
        checked: modelData === (modelData.isSink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource)
        text: Audio.nameOf(modelData)
        detail: modelData.isSink ? Icons.speaker : Icons.microphone
        onTriggered: Audio.use(modelData)
    }

    component StreamRow: ColumnLayout {
        id: stream
        required property PwNode modelData
        readonly property int percent: Audio.percentOf(modelData)
        readonly property bool muted: modelData.audio?.muted ?? false
        Layout.fillWidth: true
        spacing: 0

        MenuRow {
            Layout.fillWidth: true
            glyph: Icons.volume(stream.percent, stream.muted)
            glyphColor: stream.muted ? Theme.muted : Theme.foreground
            text: Audio.appName(stream.modelData)
            detail: stream.percent + "%"
            onTriggered: Audio.toggleNodeMute(stream.modelData)
            onWheel: wheel => {
                const steps = notches.take(wheel.angleDelta.y);
                if (steps !== 0)
                    Audio.setNodePercent(stream.modelData, stream.percent + steps * Config.steps.volume);
            }
            onExited: notches.remainder = 0
        }

        Slider {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.inset
            Layout.rightMargin: Theme.inset
            Layout.preferredHeight: Theme.inset + Theme.sliderThickness
            percent: stream.percent
            muted: stream.muted
            onMoved: value => Audio.setNodePercent(stream.modelData, value)
        }

        WheelSteps {
            id: notches
        }
    }

    MenuRow {
        Layout.fillWidth: true
        mark: MenuRow.Check
        checked: Audio.muted
        text: "mute"
        onTriggered: Audio.toggleMute()
    }

    Rule {
        Layout.fillWidth: true
    }

    Repeater {
        model: ScriptModel {
            values: Audio.outputs
        }

        DeviceRow {}
    }

    Rule {
        Layout.fillWidth: true
        visible: Audio.inputs.length > 0
    }

    Repeater {
        model: ScriptModel {
            values: Audio.inputs
        }

        DeviceRow {}
    }

    Rule {
        Layout.fillWidth: true
        visible: Audio.streams.length > 0
    }

    Repeater {
        model: ScriptModel {
            values: Audio.streams
        }

        StreamRow {}
    }
}
