import QtQuick
import QtQuick.Layouts
import qs

// An icon from the font, in a fixed width so rows line up.
Label {
    width: Theme.glyphWidth
    Layout.preferredWidth: Theme.glyphWidth
    horizontalAlignment: Text.AlignHCenter
    font.pixelSize: Theme.iconSize
}
