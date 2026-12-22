import QtQuick
import qs
import qs.services

Item {
    id: root

    readonly property string wanted: Wallpapers.current.toString()
    property var front: first
    readonly property var back: front === first ? second : first

    anchors.fill: parent

    function load(image: var): void {
        image.request = wanted;
        image.source = wanted;
    }

    // A change during a fade waits for it; loading now would replace the image underneath.
    onWantedChanged: if (!fade.running) load(back)
    Component.onCompleted: load(first)

    function settle(image: var): void {
        if (image === front || image.status !== Image.Ready || image.request !== wanted)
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
        onFinished: {
            if (root.front.request !== root.wanted) {
                root.load(root.back);
            } else {
                root.back.request = "";
                root.back.source = "";
            }
        }
    }
}
