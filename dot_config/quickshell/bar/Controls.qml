pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

// Everything that doesn't need a permanent place in the bar.
Segment {
    id: root

    property var monitor: null
    property SystemTrayItem trayItem: null

    readonly property int layoutIndex: Mango.layouts.findIndex(l => l.symbol === monitor?.layout)

    function toggle(): void {
        Popouts.toggle(root, panel);
    }

    function open(component: Component): void {
        Popouts.show(root, component, true);
    }

    function cycleLayout(delta: int): void {
        const layouts = Mango.layouts;
        if (layouts.length > 0)
            Mango.setLayout(layouts[(layoutIndex + delta + layouts.length) % layouts.length].name);
    }

    glyph: Icons.controls
    glyphColor: Popouts.isOpenFor(root) ? Theme.foreground : Theme.muted
    interactive: true
    onClicked: toggle()

    component Switch: MenuRow {
        property bool on: false
        Layout.fillWidth: true
        detail: on ? "on" : "off"
        detailColor: on ? Theme.foreground : Theme.muted
        glyphColor: on ? Theme.foreground : Theme.muted
    }

    Component {
        id: panel

        Menu {
            width: Theme.controlsWidth
            Component.onCompleted: Mango.floatingViewers++
            Component.onDestruction: Mango.floatingViewers--

            MenuRow {
                Layout.fillWidth: true
                glyph: Appearance.dark ? Icons.night : Icons.sunny
                text: "theme"
                detail: Appearance.dark ? "dark" : "light"
                onTriggered: Appearance.toggle()
            }

            Switch {
                glyph: Icons.awake
                text: "keep awake"
                on: Session.keepAwake
                onTriggered: Session.keepAwake = !Session.keepAwake
            }

            Switch {
                glyph: Icons.bellOff
                text: "do not disturb"
                on: Notifs.dnd
                onTriggered: Notifs.toggleDnd()
            }

            Switch {
                visible: Bluetooth.adapter !== null
                glyph: Bluetooth.connected.length > 0 ? Icons.bluetoothConnected
                    : on ? Icons.bluetooth : Icons.bluetoothOff
                text: "bluetooth"
                on: Bluetooth.powered
                detail: Bluetooth.connected.length > 0
                    ? Format.truncate(Bluetooth.connected.map(d => d.name).join(", "), 24) : on ? "on" : "off"
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTriggered: secondary => secondary ? Bluetooth.toggle() : root.open(bluetooth)
            }

            MenuRow {
                Layout.fillWidth: true
                glyph: Mango.focusedFloating ? Icons.floating
                    : Icons.layoutGlyphs[Mango.layouts[root.layoutIndex]?.name] ?? Icons.layoutGlyphs.tile
                text: "layout"
                detail: Mango.focusedFloating ? "floating"
                    : (Mango.layouts[root.layoutIndex]?.name ?? "").replace(/_/g, " ")
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTriggered: secondary => root.cycleLayout(secondary ? -1 : 1)
            }

            LevelRow {
                Layout.fillWidth: true
                visible: Brightness.device !== ""
                glyph: Icons.brightness(Brightness.percent)
                levelColor: Theme.foreground
                percent: Brightness.percent
                onMoved: value => Brightness.setPercent(value)
            }

            Rule {
                Layout.fillWidth: true
            }

            MenuRow {
                Layout.fillWidth: true
                glyph: Icons.cpu
                glyphColor: Theme.load(SystemUsage.cpu)
                text: "cpu"
                detail: SystemUsage.cpu + "%"
                detailColor: glyphColor
                onTriggered: root.open(processes)
            }

            MenuRow {
                Layout.fillWidth: true
                glyph: Icons.memory
                glyphColor: Theme.load(SystemUsage.memPercent)
                text: "memory"
                detail: Format.mebibytes(SystemUsage.memUsed) + "/" + Format.mebibytes(SystemUsage.memTotal)
                detailColor: glyphColor
                onTriggered: root.open(processes)
            }

            Rule {
                Layout.fillWidth: true
                visible: SystemTray.items.values.length > 0
            }

            TrayStrip {
                Layout.fillWidth: true
                visible: SystemTray.items.values.length > 0
                onDone: Popouts.close()
                onMenuRequested: item => {
                    root.trayItem = item;
                    root.open(trayMenu);
                }
            }
        }
    }

    Component {
        id: bluetooth

        BluetoothList {
            onBack: root.open(panel)
        }
    }

    Component {
        id: processes

        ProcessList {}
    }

    Component {
        id: trayMenu

        TrayMenu {
            menu: root.trayItem?.menu ?? null
            onDone: Popouts.close()
            onClosed: root.open(panel)
        }
    }
}
