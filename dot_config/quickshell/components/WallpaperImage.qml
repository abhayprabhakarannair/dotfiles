import QtQuick
import qs
import qs.services

Item {
    id: root

    readonly property string wanted: Wallpapers.currentUrl
    property var front: first
    readonly property var back: front === first ? second : first

    anchors.fill: parent

    function load(image: var, path: string): void {
        image.request = path;
        image.source = path;
    }

    onWantedChanged: {
        if (wanted === "") {
            fade.stop();
            load(front, "");
            load(back, "");
        } else if (!fade.running) {
            load(back, wanted);
        }
        // Other changes wait for the fade; loading now would replace the image underneath.
    }
    Component.onCompleted: load(first, wanted)

    function settle(image: var): void {
        if (wanted === "" || image === front || image.status !== Image.Ready || image.request !== wanted)
            return;
        image.opacity = 0;
        image.z = 1;
        front.z = 0;
        front = image;
        fade.stop();
        fade.target = image;
        fade.start();
    }

    Image {
        id: first
        property string request: ""
        anchors.fill: parent
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        onStatusChanged: root.settle(first)
    }

    Image {
        id: second
        property string request: ""
        anchors.fill: parent
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        opacity: 0
        onStatusChanged: root.settle(second)
    }

    NumberAnimation {
        id: fade
        property: "opacity"
        to: 1
        duration: Theme.motion("move").duration * 2
        easing: Theme.motion("move").easing
        // Free the old image, or reuse it for a change that came in during the fade.
        onFinished: root.load(root.back, root.front.request !== root.wanted ? root.wanted : "")
    }
}
