pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var links: Pipewire.linkGroups.values.filter(g => g.source && g.target?.isStream)

    readonly property var mic: users(links.filter(g => g.source.type === PwNodeType.AudioSource && !g.source.isStream))
    readonly property var screen: users(links.filter(g => g.source.type === PwNodeType.VideoSource && isScreencast(g.source)))
    // Programs that open /dev/video* directly, bypassing PipeWire, are not seen.
    readonly property var camera: users(links.filter(g => g.source.type === PwNodeType.VideoSource && !isScreencast(g.source)))
    readonly property bool active: mic.length > 0 || screen.length > 0 || camera.length > 0

    // xdg-desktop-portal-wlr names its screencast nodes xdpw_stream_*.
    function isScreencast(node: PwNode): bool {
        return node.name.startsWith("xdpw");
    }

    function users(groups: var): var {
        return [...new Set(groups.map(g => g.target.properties["application.name"] || g.target.name))];
    }

    PwObjectTracker {
        objects: root.links.map(g => g.target)
    }
}
