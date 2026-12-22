import QtQuick
import qs
import qs.components
import qs.services

Segment {
    id: root

    readonly property bool cpuBusy: SystemUsage.cpu >= Config.system.critical

    visible: SystemUsage.busy
    glyph: cpuBusy ? Icons.cpu : Icons.memory
    glyphColor: Theme.bad
    text: (cpuBusy ? SystemUsage.cpu : SystemUsage.memPercent) + "%"
    interactive: true
    onClicked: Popouts.toggle(root, processes)

    Component {
        id: processes

        ProcessList {}
    }
}
