/*
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtMultimedia
import QtQuick

Item {
    id: root
    property var videoOptions: null

    readonly property int startMs: videoOptions && player.duration > videoOptions.VideoStart * 1000 ? videoOptions.VideoStart * 1000 : 0
    readonly property int endMs: videoOptions && videoOptions.VideoLength > 0 ? Math.min(player.duration, startMs + videoOptions.VideoLength * 1000) : player.duration
    readonly property real soundLevel: videoOptions ? videoOptions.VideoVolume / 100 : 0
    onSoundLevelChanged: Qt.callLater(root._syncAudioTrack)
    property bool desiredPlaying: false
    property int fillMode: VideoOutput.PreserveAspectCrop
    property int firstFrameTimeout: 8000
    property int endGuard: 250
    readonly property alias source: player.source
    readonly property alias playbackState: player.playbackState
    readonly property alias mediaStatus: player.mediaStatus
    readonly property alias position: player.position
    readonly property alias duration: player.duration
    readonly property alias hasAudio: player.hasAudio
    readonly property alias hasVideo: player.hasVideo
    readonly property alias activeAudioTrack: player.activeAudioTrack
    readonly property bool ready: mediaState.firstFrameReady
    readonly property bool failed: mediaState.failed
    readonly property string firstFrameMethod: mediaState.firstFrameMethod
    readonly property int sourceGeneration: mediaState.generation

    signal readyForTransition()
    signal playbackEnded()
    signal loadFailed(string reason)

    function load(sourceUrl) {
        var generation = mediaState.generation + 1;
        mediaState.generation = generation;
        firstFrameTimer.stop();
        player.stop();
        player.source = "";
        mediaState.requestedState = MediaPlayer.StoppedState;
        mediaState.sought = false;
        mediaState.firstFrameReady = false;
        mediaState.firstFrameMethod = "";
        mediaState.failed = false;
        mediaState.endingEmitted = false;
        mediaState.priming = true;
        Qt.callLater(function() {
            if (generation !== mediaState.generation)
                return;

            firstFrameTimer.restart();
            player.source = sourceUrl;
        });
    }

    function play() {
        desiredPlaying = true;
        _reconcilePlayback();
    }

    function pause() {
        desiredPlaying = false;
        _reconcilePlayback();
    }

    function stop() {
        desiredPlaying = false;
        mediaState.priming = false;
        mediaState.requestedState = MediaPlayer.StoppedState;
        player.stop();
    }

    function unload() {
        var generation = mediaState.generation + 1;
        mediaState.generation = generation;
        firstFrameTimer.stop();
        stop();
        player.source = "";
        mediaState.sought = false;
        mediaState.firstFrameReady = false;
        mediaState.firstFrameMethod = "";
        mediaState.failed = false;
        mediaState.endingEmitted = false;
        Qt.callLater(function() {
            if (generation !== mediaState.generation)
                return;

            mediaState.requestedState = MediaPlayer.StoppedState;
            player.stop();
        });
    }

    function restart() {
        if (!player.source)
            return;

        mediaState.endingEmitted = false;
        player.position = root.startMs;
        _reconcilePlayback();
    }

    function _requestPlay() {
        if (!player.source)
            return;

        if (mediaState.requestedState === MediaPlayer.PlayingState && player.playbackState === MediaPlayer.PlayingState)
            return;

        mediaState.requestedState = MediaPlayer.PlayingState;
        player.play();
    }

    function _requestPause() {
        if (mediaState.requestedState === MediaPlayer.PausedState && player.playbackState === MediaPlayer.PausedState)
            return;

        mediaState.requestedState = MediaPlayer.PausedState;
        player.pause();
    }

    function _syncAudioTrack() {
        const track = root.soundLevel > 0 && player.audioTracks.length ? 0 : -1;
        if (player.activeAudioTrack !== track)
            player.activeAudioTrack = track;
    }

    function _reconcilePlayback() {
        if (!player.source || mediaState.failed)
            return;

        if (!mediaState.firstFrameReady) {
            if (mediaState.priming)
                _requestPlay();

            return;
        }
        if (mediaState.endingEmitted)
            _requestPause();
        else if (desiredPlaying)
            _requestPlay();
        else
            _requestPause();
    }

    function _markFirstFrame(method) {
        if (mediaState.firstFrameReady || mediaState.failed || !player.source)
            return;

        mediaState.firstFrameReady = true;
        mediaState.firstFrameMethod = method;
        mediaState.priming = false;
        firstFrameTimer.stop();
        _reconcilePlayback();
        readyForTransition();
    }

    function _fail(reason) {
        if (mediaState.failed)
            return;

        mediaState.failed = true;
        mediaState.priming = false;
        firstFrameTimer.stop();
        player.stop();
        player.source = "";
        mediaState.requestedState = MediaPlayer.StoppedState;
        loadFailed(reason);
    }

    onDesiredPlayingChanged: _reconcilePlayback()

    QtObject {
        id: mediaState

        property int generation: 0
        property bool sought: false
        property int requestedState: MediaPlayer.StoppedState
        property bool priming: false
        property bool firstFrameReady: false
        property bool failed: false
        property bool endingEmitted: false
        property string firstFrameMethod: ""
    }

    VideoOutput {
        id: videoView

        anchors.fill: parent
        fillMode: root.fillMode
    }

    AudioOutput {
        id: silentAudioOutput

        muted: !root.desiredPlaying || !mediaState.firstFrameReady || root.soundLevel <= 0
        volume: root.soundLevel
    }

    MediaPlayer {
        id: player

        activeAudioTrack: -1
        audioOutput: silentAudioOutput
        playbackRate: root.videoOptions ? Math.max(0.25, root.videoOptions.VideoSpeed / 100) : 1
        loops: 1
        videoOutput: videoView

        onActiveTracksChanged: Qt.callLater(root._syncAudioTrack)
        onErrorOccurred: function(error, errorString) {
            root._fail("media-error-" + error + ": " + errorString);
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.InvalidMedia)
                root._fail("invalid-media: " + errorString);
            else if (mediaStatus === MediaPlayer.EndOfMedia) {
                if (!mediaState.endingEmitted) {
                    mediaState.endingEmitted = true;
                    root.playbackEnded();
                }
            }
            else if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                if (!mediaState.sought && player.seekable && root.startMs > 0) {
                    mediaState.sought = true;
                    player.position = root.startMs;
                }
                root._syncAudioTrack();
                root._reconcilePlayback();
            }
        }
        onPlaybackStateChanged: Qt.callLater(root._reconcilePlayback)
        onPositionChanged: function(position) {
            if (!mediaState.firstFrameReady && position > 0 && (duration <= 0 || position < duration))
                root._markFirstFrame("position");
            if (mediaState.firstFrameReady && !mediaState.endingEmitted && duration > 0 && position > 0 && root.endMs - position <= Math.min(root.endGuard, (root.endMs - root.startMs) / 10)) {
                mediaState.endingEmitted = true;
                root._requestPause();
                root.playbackEnded();
            }
        }
        onTracksChanged: root._syncAudioTrack()
    }

    Connections {
        target: videoView.videoSink

        function onVideoFrameChanged(frame) {
            var generation = mediaState.generation;
            Qt.callLater(function() {
                if (generation !== mediaState.generation)
                    return;

                var size = videoView.videoSink.videoSize;
                if (size.width > 0 && size.height > 0)
                    root._markFirstFrame("videoSink");
            });
        }
    }

    Timer {
        id: firstFrameTimer

        interval: root.firstFrameTimeout
        repeat: false
        onTriggered: root._fail("first-frame-timeout")
    }
}
