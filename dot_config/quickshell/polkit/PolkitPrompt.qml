pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Polkit
import qs
import qs.components

PromptWindow {
    id: root

    readonly property AuthFlow flow: agent.flow
    property string failure: ""
    readonly property string note: flow?.supplementaryMessage ?? ""
    readonly property bool noteAboutFinger: /finger|swipe/i.test(note)
    // PAM asks for the finger first and only takes a password once that gives up.
    readonly property bool fingerWaiting: noteAboutFinger && flow?.isResponseRequired === false

    namespace: "shell-polkit"
    shown: flow !== null && !flow.isCompleted
    onDismissed: flow?.cancelAuthenticationRequest()
    onShownChanged: {
        failure = "";
        prompt.input.text = "";
        if (shown)
            prompt.input.forceActiveFocus();
    }

    PolkitAgent {
        id: agent
    }

    Connections {
        target: root.flow
        function onAuthenticationFailed() { root.failure = "wrong password"; }
    }

    PasswordPrompt {
        id: prompt
        width: parent.width
        header: root.flow?.message ?? ""
        placeholder: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "").toLowerCase()
        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
        status: root.failure || (root.noteAboutFinger ? "" : root.note)
        error: root.failure.length > 0 || root.flow?.supplementaryIsError === true
        ready: root.flow?.isResponseRequired === true
        inputShown: !root.fingerWaiting
        finger: !root.fingerWaiting ? "" : fingerError ? "not recognized, try again" : "touch sensor"
        fingerError: root.fingerWaiting && root.flow.supplementaryIsError
        onSubmitted: password => {
            root.failure = "";
            root.flow.submit(password);
        }
        onCancelled: root.dismissed()
    }
}
