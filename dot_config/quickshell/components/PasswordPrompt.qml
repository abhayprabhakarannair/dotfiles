import QtQuick
import qs

Column {
    id: root

    property alias header: heading.text
    property alias detail: detail.text
    property alias placeholder: input.placeholder
    property alias echoMode: input.echoMode
    property string status: ""
    property bool error: false
    property string finger: ""
    property bool fingerError: false
    property bool ready: true
    property bool inputShown: true
    property bool holdFocus: false
    readonly property alias input: input

    signal submitted(string password)
    signal cancelled()

    spacing: Theme.gap

    Row {
        x: Theme.gap
        topPadding: Theme.gap
        bottomPadding: Theme.gap
        spacing: Theme.columns(2)

        Label {
            id: heading
            width: root.detail.length > 0 ? implicitWidth : root.width - Theme.gap * 2
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }

        Label {
            id: detail
            visible: text.length > 0
            color: Theme.muted
        }
    }

    Rule {
        width: parent.width
    }

    // Stays visible when not shown, so it keeps the focus and Escape still works.
    PromptInput {
        id: input
        x: Theme.gap
        width: parent.width - x * 2
        height: root.inputShown ? Theme.cellHeight : 0
        opacity: root.inputShown ? 1 : 0
        echoMode: TextInput.Password
        focus: true
        onAccepted: {
            if (text.length === 0 || !root.ready)
                return;
            root.submitted(text);
            text = "";
        }
        Keys.onEscapePressed: root.cancelled()
        onActiveFocusChanged: if (!activeFocus && root.holdFocus) forceActiveFocus()
    }

    Label {
        x: Theme.gap
        height: Theme.cellHeight
        verticalAlignment: Text.AlignVCenter
        visible: text.length > 0
        text: root.status
        color: root.error ? Theme.critical : Theme.muted
    }

    Row {
        id: fingerRow
        readonly property color tint: root.fingerError ? Theme.critical : Theme.muted
        x: Theme.gap
        height: Theme.em(2.2)
        visible: root.finger.length > 0
        spacing: Theme.inset

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.fingerprint
            font.pixelSize: Theme.em(1.7)
            color: fingerRow.tint
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.finger
            color: fingerRow.tint
        }
    }
}
