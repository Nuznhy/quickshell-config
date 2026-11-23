pragma Singleton
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    readonly property var players: Mpris.players.values
    property MprisPlayer selectedPlayer: null
    readonly property var player: selectedPlayer || players.find(item => item.isPlaying)
        || players.find(item => item.playbackState === MprisPlaybackState.Paused && item.trackTitle.length > 0)
        || (players.length > 1 ? players[0] : null)
    onPlayersChanged: {
        if (selectedPlayer && !players.includes(selectedPlayer)) {
            selectedPlayer = null;
        }
    }
}
