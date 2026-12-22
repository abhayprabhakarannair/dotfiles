import QtQuick
import qs

// A horizontal level track; drag or click to set. Fills its height for hit area.
Item {
    id: root

    property real percent: 0
    property bool muted: false
    readonly property bool active: pointer.containsMouse || pointer.pressed

    signal moved(real value)

    property color level: Theme.accent
    property color fill: muted ? Theme.muted : level
    Behavior on fill { Motion {} }

    implicitHeight: Theme.inset * 2 + Theme.sliderThickness

    function valueAt(x: real): real {
        return Math.max(0, Math.min(100, x / width * 100));
    }

    Glide {
        id: glide
        to: root.width * Math.max(0, Math.min(100, root.percent)) / 100
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.width
        height: Theme.sliderThickness
        color: Theme.border
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: glide.start
        height: Theme.sliderThickness
        color: root.fill
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: glide.start
        width: glide.end - glide.start
        height: Theme.sliderThickness
        color: root.fill
        opacity: 0.5
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => root.moved(root.valueAt(mouse.x))
        onPositionChanged: mouse => {
            if (pressed)
                root.moved(root.valueAt(mouse.x));
        }
    }
}
