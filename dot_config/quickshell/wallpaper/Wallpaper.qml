import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: Theme.desktop
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "shell-wallpaper"

    WallpaperImage {}

    // Here because the wallpaper, unlike the bar, is never hidden.
    IdleInhibitor {
        window: root
        enabled: Session.keepAwake
    }
}
