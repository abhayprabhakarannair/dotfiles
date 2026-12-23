pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs

Singleton {
    id: root

    property bool locked: false
    property bool secure: false
    property bool keepAwake: false
    readonly property bool checking: pam.active
    property string failure: ""
    property string pending: ""

    function lock(): void {
        failure = "";
        locked = true;
    }

    function authenticate(password: string): void {
        if (pam.active)
            return;
        pending = password;
        failure = "";
        pam.start();
    }

    function suspend(): void { Logind.suspend(); }
    function reboot(): void { Logind.reboot(); }
    function powerOff(): void { Logind.powerOff(); }
    function logout(): void { Mango.quit(); }

    onLockedChanged: {
        if (locked)
            Fingerprint.start();
        else
            Fingerprint.stop();
        Hooks.run(locked ? "lock" : "unlock", {});
    }

    Connections {
        target: Fingerprint
        function onRecognized(): void { root.locked = false; }
    }

    // Hold sleep until every screen is locked, so resume never shows the desktop.
    Binding {
        target: Logind
        property: "inhibitSleep"
        restoreMode: Binding.RestoreNone
        value: !root.secure
    }

    Binding {
        target: Logind
        property: "lockedHint"
        restoreMode: Binding.RestoreNone
        value: root.locked
    }

    Connections {
        target: Logind

        function onPrepareForSleep(start: bool): void {
            if (start)
                root.lock();
            else
                Fingerprint.resume();
            Hooks.run(start ? "sleep" : "resume", {});
        }
        function onLockRequested(): void { root.lock(); }
        function onUnlockRequested(): void { root.locked = false; }
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellPath("pam")
        config: "lock"
        onPamMessage: {
            if (responseRequired) {
                respond(root.pending);
                root.pending = "";
            }
        }
        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success)
                root.locked = false;
            else
                root.failure = result === PamResult.Failed ? "wrong password" : PamResult.toString(result);
        }
    }

    IdleMonitor {
        timeout: Config.idle.lock
        enabled: timeout > 0
        onIsIdleChanged: if (isIdle) root.lock()
    }

    IdleMonitor {
        timeout: Config.idle.screenOff
        enabled: timeout > 0
        onIsIdleChanged: {
            Mango.setScreensPowered(!isIdle);
            if (isIdle)
                Fingerprint.pause();
            else
                Fingerprint.resume();
        }
    }
}
