pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth as Bt
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

Menu {
    Component.onCompleted: Bluetooth.discovering = true
    Component.onDestruction: Bluetooth.discovering = false

    MenuRow {
        Layout.fillWidth: true
        mark: MenuRow.Check
        checked: Bluetooth.powered
        text: "bluetooth"
        onTriggered: Bluetooth.toggle()
    }

    Rule {
        Layout.fillWidth: true
        visible: Bluetooth.powered && Bluetooth.devices.length > 0
    }

    Repeater {
        model: ScriptModel {
            values: Bluetooth.powered ? Bluetooth.devices : []
        }

        MenuRow {
            required property Bt.BluetoothDevice modelData
            Layout.fillWidth: true
            glyph: modelData.connected ? Icons.bluetoothConnected : Icons.bluetooth
            glyphColor: modelData.connected ? Theme.foreground : Theme.muted
            text: modelData.name
            textColor: modelData.connected || modelData.paired ? Theme.foreground : Theme.muted
            detail: armed ? "again to forget" : modelData.pairing ? "pairing…"
                : modelData.connected && modelData.batteryAvailable ? Format.percent(modelData.battery)
                : modelData.paired ? "" : "new"
            detailColor: modelData.connected && modelData.batteryAvailable
                ? Theme.supply(modelData.battery * 100, Config.battery.low, Config.battery.critical) : Theme.muted
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTriggered: secondary => {
                if (!secondary)
                    Bluetooth.activate(modelData);
                else if (modelData.paired && confirmed())
                    Bluetooth.forget(modelData);
            }
        }
    }
}
