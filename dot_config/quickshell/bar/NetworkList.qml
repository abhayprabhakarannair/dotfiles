pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking as Nm
import qs
import qs.components
import qs.services

Menu {
    Component.onCompleted: Network.scanning = true
    Component.onDestruction: Network.scanning = false

    MenuRow {
        Layout.fillWidth: true
        mark: MenuRow.Check
        checked: Network.wifiEnabled
        text: "wi-fi"
        onTriggered: Network.setWifiEnabled(!Network.wifiEnabled)
    }

    Rule {
        Layout.fillWidth: true
        visible: Network.wifiEnabled && Network.networks.length > 0
    }

    Repeater {
        model: ScriptModel {
            values: Network.wifiEnabled ? Network.networks : []
        }

        MenuRow {
            required property Nm.WifiNetwork modelData
            Layout.fillWidth: true
            readonly property int strength: Math.round(modelData.signalStrength * 100)
            glyph: Icons.wifi(strength)
            glyphColor: Theme.signal(strength)
            text: modelData.name
            detail: armed ? "again to forget" : modelData.stateChanging ? "…" : (modelData.connected ? "connected " : Network.secured(modelData) ? "" : "open ") + strength + "%"
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTriggered: secondary => {
                if (!secondary)
                    Network.choose(modelData);
                else if (modelData.known && confirmed())
                    Network.forget(modelData);
            }
        }
    }
}
