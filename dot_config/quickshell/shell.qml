pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar
import qs.launcher
import qs.lock
import qs.notifications
import qs.osd
import qs.polkit
import qs.services
import qs.wallpaper
import qs.wifi

ShellRoot {
    id: root

    Component.onCompleted: Hooks.run("startup", {})

    readonly property var screens: Quickshell.screens.filter(screen => screen.name !== ""
        && (Config.bar.screenNames.length === 0 || Config.bar.screenNames.indexOf(screen.name) !== -1))

    readonly property ShellScreen barScreen: screens.find(screen => screen.name === Mango.focusedName)
        ?? screens[0] ?? null

    LazyLoader {
        id: onScreen
        active: root.barScreen !== null

        Scope {
            readonly property alias bar: bar
            readonly property alias osd: osd

            Bar {
                id: bar
                screen: root.barScreen
            }

            Osd {
                id: osd
                screen: root.barScreen
            }

            NotificationPopup {
                screen: root.barScreen
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Wallpaper {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Launcher {
        id: launcher
        screen: root.barScreen
    }

    LockScreen {}

    PolkitPrompt {}

    WifiPrompt {}

    IpcHandler {
        target: "launcher"

        function toggle(): void { launcher.toggle("apps"); }
        function windows(): void { launcher.toggle("windows"); }
        function clipboard(): void { launcher.toggle("clipboard"); }
        function calc(): void { launcher.toggle("calc"); }
        function emoji(): void { launcher.toggle("emoji"); }
        // Used by `qs-dmenu`: lines to choose from, a response socket, a prompt.
        function dmenu(input: string, address: string, prompt: string): bool { return launcher.dmenu(input, address, prompt); }
        function hide(): void { launcher.hide(); }
    }

    IpcHandler {
        target: "bar"

        function toggle(): void { onScreen.item?.bar.toggle(); }
        function controls(): void { onScreen.item?.bar.toggleControls(); }
    }

    IpcHandler {
        target: "media"

        function playPause(): void { Media.playPause(); }
        function next(): void { Media.next(); }
        function previous(): void { Media.previous(); }
    }

    IpcHandler {
        target: "network"

        function toggleWifi(): void { Network.setWifiEnabled(!Network.wifiEnabled); }
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void { Bluetooth.toggle(); }
    }

    IpcHandler {
        target: "notifications"

        function toggleDnd(): void { Notifs.toggleDnd(); }
    }

    IpcHandler {
        target: "screenshot"

        function take(kind: string): void { Screenshot.take(kind); }
        function record(kind: string): void { Recorder.toggle(kind); }
        function stopRecording(): void { Recorder.stop(); }
    }

    IpcHandler {
        target: "wallpaper"

        function next(): void { Wallpapers.next(); }
        function set(path: string): void { Wallpapers.set(path); }
        function current(): string { return Wallpapers.current.toString(); }
    }

    IpcHandler {
        target: "session"

        function lock(): void { Session.lock(); }
    }

    IpcHandler {
        target: "shell"

        function reloadTheme(): void { Scheme.reload(); }
        function toggleTheme(): void { Appearance.toggle(); }
        function reloadConfig(): void { Config.reload(); }
        function focusOrLaunch(appId: string, command: string): void { Windows.focusOrLaunch(appId, command); }

        function status(): string {
            return JSON.stringify({
                bar: onScreen.item?.bar.status() ?? null,
                osd: onScreen.item?.osd.shown ?? null,
                notifications: { count: Notifs.count, dnd: Notifs.dnd, popups: Notifs.popups.map(n => n.summary) },
                mango: {
                    focused: Mango.focusedName,
                    tagCount: Mango.tagCount,
                    layouts: Mango.layouts.map(l => l.name),
                    monitors: Mango.monitors
                },
                audio: { percent: Audio.percent, muted: Audio.muted, micMuted: Audio.micMuted },
                session: { locked: Session.locked, secure: Session.secure, failure: Session.failure, keepAwake: Session.keepAwake },
                fingerprint: { enrolled: Fingerprint.enrolled, missed: Fingerprint.missed, exhausted: Fingerprint.exhausted },
                brightness: Brightness.percent,
                network: { name: Network.name, signal: Network.signal },
                battery: { percent: Battery.percent, status: Battery.status },
                bluetooth: { powered: Bluetooth.powered, connected: Bluetooth.connected.map(d => d.name) },
                system: { cpu: SystemUsage.cpu, memPercent: SystemUsage.memPercent },
                privacy: { mic: Privacy.mic, screen: Privacy.screen, camera: Privacy.camera },
                recording: Recorder.recording ? Recorder.file : null,
                wallpaper: Wallpapers.current.toString()
            });
        }
    }
}
