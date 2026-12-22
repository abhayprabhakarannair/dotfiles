import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

RowLayout {
    id: root

    property var monitor: null
    readonly property alias controls: controls

    spacing: 0

    NowPlaying {
        visible: Media.player !== null
    }

    Segment {
        visible: Recorder.recording
        glyph: Icons.record
        text: Format.elapsed(Recorder.started, clock.date)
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

    System {}

    Segment {
        id: network
        glyph: Network.wifi ? Icons.wifi(Network.signal) : Network.wired ? Icons.ethernet : Icons.networkOff
        glyphColor: Network.wifi ? Theme.signal(Network.signal) : Network.wired ? Theme.foreground : Theme.fair
        text: Network.wifi ? Network.signal + "%" : ""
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
        glyph: Icons.volume(Audio.percent, Audio.muted)
        glyphColor: Theme.loudness(Audio.percent, Audio.muted)
        text: Audio.percent + "%"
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

    Segment {
        id: battery
        visible: Battery.present
        glyph: Icons.battery(Battery.percent, Battery.charging)
        glyphColor: Battery.charging ? Theme.foreground
            : Theme.supply(Battery.percent, Config.battery.low, Config.battery.critical)
        text: Battery.percent + "%"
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

    Controls {
        id: controls
        monitor: root.monitor
    }
}
