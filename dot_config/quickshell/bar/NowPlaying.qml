import Quickshell.Services.Mpris
import qs
import qs.components
import qs.services
import "../lib/format.mjs" as Format

Segment {
    readonly property MprisPlayer player: Media.player

    glyph: player?.isPlaying ? Icons.music : Icons.pause
    text: Format.truncate(Format.oneLine(player?.trackTitle || player?.identity || ""), 24)
    textColor: player?.isPlaying ? Theme.foreground : Theme.muted
    tooltip: player ? [
        { text: Format.truncate(Format.oneLine(player.trackTitle || player.identity), 60) },
        { text: Format.truncate(Format.oneLine(player.trackArtist), 60), muted: true },
        { text: player.trackTitle ? player.identity : "", muted: true }
    ] : []
    interactive: true
    rightClickable: true
    onClicked: Media.playPause()
    onRightClicked: Media.next()
}
