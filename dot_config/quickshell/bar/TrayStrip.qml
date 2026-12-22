pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components
import "../lib/tray.mjs" as Tray

Flickable {
    id: root

    signal done()
    signal menuRequested(SystemTrayItem item)

    implicitWidth: row.implicitWidth + Theme.inset
    implicitHeight: Theme.cellHeight
    contentWidth: implicitWidth
    contentHeight: height
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    WheelHandler {
        target: null
        onWheel: event => {
            const delta = event.pixelDelta.y || event.pixelDelta.x
                || (event.angleDelta.y || event.angleDelta.x) / 120 * Theme.iconSize * 2;
            root.contentX = Math.max(0, Math.min(root.contentWidth - root.width, root.contentX - delta));
        }
    }

    Row {
        id: row
        height: root.height
        spacing: Theme.gutter

        Repeater {
            model: SystemTray.items

            MouseArea {
                id: cell
                required property SystemTrayItem modelData
                width: Theme.iconSize + Theme.cellPadding * 2
                height: row.height
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor

                function triggerOpenAction(): bool {
                    const names = [modelData.title, modelData.id];
                    const openEntry = menuOpener.children.values.find(entry =>
                        entry.enabled && !entry.isSeparator && Tray.opensApp(entry.text, names));
                    if (!openEntry)
                        return false;
                    openEntry.triggered();
                    return true;
                }

                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                        root.menuRequested(modelData);
                        return;
                    }
                    if (mouse.button === Qt.MiddleButton) {
                        if (modelData.onlyMenu && modelData.hasMenu) {
                            root.menuRequested(modelData);
                            return;
                        }
                        modelData.secondaryActivate();
                        root.done();
                        return;
                    }
                    if (cell.triggerOpenAction()) {
                        root.done();
                        return;
                    }
                    if (modelData.onlyMenu && modelData.hasMenu) {
                        root.menuRequested(modelData);
                        return;
                    }
                    modelData.activate();
                    root.done();
                }

                QsMenuOpener {
                    id: menuOpener
                    menu: cell.modelData.hasMenu ? cell.modelData.menu : null
                }

                HoverFill {
                    active: cell.containsMouse
                    pressed: cell.pressed
                }

                Icon {
                    anchors.centerIn: parent
                    source: cell.modelData.icon
                }
            }
        }
    }
}
