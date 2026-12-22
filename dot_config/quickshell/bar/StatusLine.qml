import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

RowLayout {
    spacing: Theme.gutter

    NowPlaying {
        visible: Media.player !== null
    }

    Segment {
        visible: Recorder.recording
        text: Icons.record + " " + Format.elapsed(Recorder.started, clock.date)
        textColor: Theme.critical
        tooltip: [{ text: "recording" }, { text: "click to stop", muted: true }]
        interactive: true
        onClicked: Recorder.stop()

        SystemClock {
            id: clock
            precision: SystemClock.Seconds
            enabled: Recorder.recording
        }
    }

    Segment {
        visible: Privacy.active
        text: [Privacy.mic.length > 0 ? Icons.microphone : "",
            Privacy.screen.length > 0 ? Icons.screenShare : "",
            Privacy.camera.length > 0 ? Icons.camera : ""].filter(Boolean).join(" ")
        textColor: Theme.warning
        tooltip: [["mic", Privacy.mic], ["screen", Privacy.screen], ["camera", Privacy.camera]]
            .filter(([, apps]) => apps.length > 0)
            .map(([kind, apps]) => ({ prefix: kind, text: "  " + apps.join(", ") }))
    }

    Notifications {}

    Segment {
        text: Session.keepAwake ? Icons.awake : Icons.awakeOff
        textColor: Session.keepAwake ? Theme.accent : Theme.muted
        tooltip: [{ text: Session.keepAwake ? "keeping awake"
            : Config.idle.lock > 0 ? "locks after " + Math.round(Config.idle.lock / 60) + " min idle"
            : "no idle lock" }]
        interactive: true
        onClicked: Session.keepAwake = !Session.keepAwake
    }

    Segment {
        text: Appearance.dark ? Icons.night : Icons.sunny
        textColor: Theme.accent
        tooltip: [{ text: Appearance.dark ? "dark" : "light" }, { text: "click to switch", muted: true }]
        interactive: true
        onClicked: Appearance.toggle()
    }

    Segment {
        id: bluetooth
        visible: Bluetooth.adapter !== null
        text: !Bluetooth.powered ? Icons.bluetoothOff
            : Bluetooth.connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
        textColor: Bluetooth.connected.length > 0 ? Theme.accent : Theme.muted
        tooltip: Bluetooth.connected.map(d => ({
            text: d.name + (d.batteryAvailable ? "  " + Format.percent(d.battery) : "")
        }))
        interactive: true
        rightClickable: true
        onClicked: Popouts.toggle(bluetooth, bluetoothList)
        onRightClicked: Bluetooth.toggle()

        Component {
            id: bluetoothList
            BluetoothList {}
        }
    }

    Segment {
        visible: Brightness.device !== ""
        text: Icons.brightness(Brightness.percent)
        textColor: Theme.muted
        scrollable: true
        onScrolled: steps => Brightness.adjust(steps)
    }

    Segment {
        id: network
        text: Network.wifi ? Icons.wifi(Network.signal) : Network.wired ? Icons.ethernet : Icons.networkOff
        textColor: Network.wifi || Network.wired ? Theme.muted : Theme.warning
        tooltip: [
            { text: Network.device ? Network.name : "disconnected" },
            { text: Network.wifi ? Network.signal + "% signal" : "", muted: true }
        ]
        interactive: true
        rightClickable: true
        onClicked: Popouts.toggle(network, networkList)
        onRightClicked: Network.setWifiEnabled(!Network.wifiEnabled)

        Component {
            id: networkList
            NetworkList {}
        }
    }

    Segment {
        id: volume
        text: Icons.volume(Audio.percent, Audio.muted)
        textColor: Audio.muted ? Theme.muted : Theme.foreground
        interactive: true
        rightClickable: true
        scrollable: true
        onClicked: Popouts.toggle(volume, audioList)
        onRightClicked: Audio.toggleMute()
        onScrolled: steps => Audio.adjust(steps)

        Component {
            id: audioList
            AudioList {}
        }
    }

    System {}

    Segment {
        id: battery
        visible: Battery.present
        text: Icons.battery(Battery.percent, Battery.charging)
        textColor: Battery.level === Battery.Critical ? Theme.critical
            : Battery.level === Battery.Warning ? Theme.warning : Theme.muted
        readonly property string usage: (Battery.timeLeft > 0
            ? [Format.duration(Battery.timeLeft) + (Battery.charging ? " to full" : " left")] : [])
            .concat(Battery.watts > 0 ? [Battery.watts.toFixed(1) + " W"] : [])
            .join(", ")
        tooltip: [{ text: Battery.percent + "%" }, { text: usage, muted: true }]
        interactive: true
        onClicked: Popouts.toggle(battery, profileList)

        Component {
            id: profileList
            ProfileList {}
        }
    }

    Tray {
        visible: SystemTray.items.values.length > 0
    }
}
