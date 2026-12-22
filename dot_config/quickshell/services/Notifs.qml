pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs

Singleton {
    id: root

    readonly property int count: server.trackedNotifications.values.length
    readonly property var list: server.trackedNotifications.values.slice().reverse()
    property list<QtObject> popups: []
    property alias dnd: state.dnd

    function clear(): void {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
    }

    function activate(n: var): void {
        const action = n.actions.find(a => a.identifier === "default");
        if (action)
            action.invoke();
        else
            n.dismiss();
    }

    function post(summary: string, body: string, critical: bool): void {
        Quickshell.execDetached(["notify-send", "--app-name=shell",
            "--urgency=" + (critical ? "critical" : "normal"), "--", summary, body]);
    }

    function toggleDnd(): void {
        dnd = !dnd;
        if (dnd)
            for (const n of popups.filter(held))
                hidePopup(n);
    }

    function held(n: var): bool {
        return dnd && n.urgency !== NotificationUrgency.Critical;
    }

    function popupDuration(n: var): int {
        if (n.urgency === NotificationUrgency.Critical || n.expireTimeout === 0)
            return 0;
        return n.expireTimeout > 0 ? n.expireTimeout : Config.notifications.timeout;
    }

    // Senders may pick their own sound (sound-file) or ask for none (suppress-sound).
    function chime(n: var): void {
        const file = n.hints["sound-file"] || Config.notifications.sound;
        if (held(n) || n.hints["suppress-sound"] || !file)
            return;
        Quickshell.execDetached(["pw-play", file]);
    }

    function show(n: var): void {
        if (held(n))
            return;
        const stack = [n].concat(popups.filter(p => p !== n));
        popups = stack.slice(0, Config.notifications.maxPopups);
        for (const old of stack.slice(Config.notifications.maxPopups))
            hidePopup(old);
    }

    function hidePopup(n: var): void {
        removePopup(n);
        if (n.transient)
            n.expire();
    }

    function removePopup(n: var): void {
        popups = popups.filter(p => p !== n);
    }

    PersistentProperties {
        id: state
        reloadableId: "notifications"
        property bool dnd: false
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        keepOnReload: true
        extraHints: ["sound"]
        onNotification: n => {
            // A reload hands every kept notification back; those were already announced.
            const announce = !n.lastGeneration;
            if (announce)
                root.chime(n);
            if (n.transient && (!announce || root.held(n)))
                return;
            n.tracked = true;
            n.closed.connect(() => root.removePopup(n));
            n.summaryChanged.connect(() => root.show(n));
            n.bodyChanged.connect(() => root.show(n));
            if (announce)
                root.show(n);
        }
    }

    Instantiator {
        model: ScriptModel {
            values: [...root.popups]
        }

        Timer {
            id: expiry
            required property Notification modelData
            readonly property string content: expiry.modelData.summary + expiry.modelData.body
            interval: root.popupDuration(expiry.modelData)
            running: interval > 0
            onContentChanged: if (interval > 0) restart()
            onTriggered: root.hidePopup(expiry.modelData)
        }
    }
}
