pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import qs

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNodeAudio audio: sink?.audio ?? null
    readonly property bool muted: audio?.muted ?? false
    readonly property int percent: percentOf(sink)

    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property int micPercent: percentOf(source)

    property PwNode heard: null
    property PwNode heardSource: null

    signal levelChanged()
    signal micChanged()

    function hear(): void {
        if (audio && sink === heard)
            levelChanged();
        heard = audio ? sink : null;
    }

    function hearSource(): void {
        if (source?.audio && source === heardSource)
            micChanged();
        heardSource = source?.audio ? source : null;
    }

    onPercentChanged: hear()
    onMutedChanged: hear()
    onMicMutedChanged: hearSource()

    readonly property var outputs: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSink)
    readonly property var inputs: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)
    readonly property var streams: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream && n.audio)

    function nameOf(node: PwNode): string {
        return node.description || node.nickname || node.name;
    }

    function appName(node: PwNode): string {
        return node.properties["application.name"] || nameOf(node);
    }

    function percentOf(node: PwNode): int {
        return Math.round(Math.min(1, node?.audio?.volume ?? 0) * 100);
    }

    function use(node: PwNode): void {
        if (node.isSink)
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
    }

    function toggleMute(): void {
        toggleNodeMute(sink);
    }

    function adjust(steps: int): void {
        setPercent(percent + steps * Config.steps.volume);
    }

    function setPercent(value: real): void {
        setNodePercent(sink, value);
    }

    function toggleNodeMute(node: PwNode): void {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    function setNodePercent(node: PwNode, value: real): void {
        if (node?.audio)
            node.audio.volume = Math.max(0, Math.min(100, value)) / 100;
    }

    PwObjectTracker {
        objects: [root.sink, root.source, ...root.streams].filter(Boolean)
    }
}
