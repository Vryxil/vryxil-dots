pragma Singleton

// Lo que está sonando, venga de la aplicación que venga (MPRIS). La barra, el tocador,
// el reproductor y las teclas multimedia miran aquí, así que siempre hablan de lo mismo.
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    // playerctld repite a otro reproductor con distinto nombre: contarlo sería verlo dos veces.
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))
    property string chosen: ""              // el último que empezó a sonar, o el elegido a mano
    readonly property var player: players.find(p => p.dbusName === chosen) ?? players.find(p => p.isPlaying) ?? players[0] ?? null

    readonly property bool active: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string source: player?.identity ?? ""
    readonly property string title: player?.trackTitle || source
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string album: player?.trackAlbum ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property string track: player ? `${player.dbusName} ${title} ${artist} ${album}` : ""
    readonly property real length: player?.lengthSupported && player.length > 0 ? player.length : 0
    readonly property bool seekable: (player?.canSeek ?? false) && (player?.positionSupported ?? false) && length > 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0
    property int direction: 1               // hacia dónde pasa la página: 1 siguiente, -1 anterior

    // La posición no avisa sola: se pregunta una vez por segundo, y solo mientras alguien la mira.
    property real position: 0
    property int watchers: 0
    function read(): void { position = player?.positionSupported ? player.position : 0; }
    onPlayerChanged: read()
    onTrackChanged: read()
    onWatchersChanged: if (watchers > 0) read()
    Timer { running: root.watchers > 0 && root.playing; repeat: true; interval: 1000; onTriggered: root.read() }
    Connections { target: root.player; function onPositionChanged(): void { root.read(); } }

    function toggle(): void { if (player?.canTogglePlaying) player.togglePlaying(); }
    function next(): void { if (player?.canGoNext) { direction = 1; player.next(); } }
    function previous(): void { if (player?.canGoPrevious) { direction = -1; player.previous(); } }
    function stop(): void { if (player?.canControl) player.stop(); }
    function seekTo(seconds: real): void {
        if (!seekable)
            return;
        position = Math.max(0, Math.min(length - 0.5, seconds));
        player.position = position;
    }
    function shuffle(): void { if (player?.shuffleSupported) player.shuffle = !player.shuffle; }
    // No repetir → repetir todo → repetir una.
    function loop(): void {
        if (player?.loopSupported)
            player.loopState = ({ [MprisLoopState.None]: MprisLoopState.Playlist, [MprisLoopState.Playlist]: MprisLoopState.Track })[player.loopState] ?? MprisLoopState.None;
    }
    readonly property bool shuffled: player?.shuffleSupported ? player.shuffle : false
    readonly property bool looping: player?.loopSupported ? player.loopState !== MprisLoopState.None : false
    readonly property bool loopingOne: player?.loopSupported ? player.loopState === MprisLoopState.Track : false
    function pick(p: var): void { chosen = p.dbusName; }
    function step(d: int): void {
        if (players.length > 1)
            pick(players[(players.indexOf(player) + d + players.length) % players.length]);
    }
    function clock(seconds: real): string {
        const s = Math.max(0, Math.floor(seconds)), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
        return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0");
    }

    Instantiator {
        model: ScriptModel { values: root.players }
        Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged(): void { if (modelData.isPlaying) root.pick(modelData); }
            Component.onCompleted: onIsPlayingChanged()
        }
    }
}
