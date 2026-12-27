/*
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Window

Item {
    id: root
    property var videoOptions: null

    property int fillMode: Image.PreserveAspectCrop
    property size sourceSize: Qt.size(0, 0)
    property bool activePlayback: false
    readonly property string mediaKind: mediaState.mediaKind
    readonly property string sourcePath: mediaState.sourcePath
    readonly property string sourceUrl: mediaState.sourceUrl
    readonly property bool ready: mediaState.ready
    readonly property bool failed: mediaState.failed

    signal readyForTransition()
    signal loadFailed(string reason)
    signal playbackEnded()

    function load(entry) {
        unload();
        if (!entry)
            return;

        mediaState.sourcePath = String(entry.path || "");
        mediaState.sourceUrl = String(entry.url || entry.path || "");
        mediaState.mediaKind = String(entry.kind || "image");
        mediaState.failed = false;
        if (mediaState.mediaKind === "video") {
            videoLoader.setSource(Qt.resolvedUrl("VideoSurface.qml"), {
                "videoOptions": Qt.binding(function() { return root.videoOptions; }),
                "desiredPlaying": root.activePlayback,
                "fillMode": root.videoFillMode()
            });
            videoLoader.active = true;
        } else {
            image.source = mediaState.sourceUrl;
        }
    }

    function unload() {
        image.source = "";
        if (videoLoader.item)
            videoLoader.item.unload();
        videoLoader.active = false;
        mediaState.sourcePath = "";
        mediaState.sourceUrl = "";
        mediaState.mediaKind = "none";
        mediaState.ready = false;
        mediaState.failed = false;
    }

    function restartVideo() {
        if (mediaState.mediaKind === "video" && videoLoader.item)
            videoLoader.item.restart();
    }

    function videoFillMode() {
        if (root.fillMode === Image.Stretch)
            return 0;
        if (root.fillMode === Image.PreserveAspectFit)
            return 1;
        return 2;
    }

    function syncVideoProperties() {
        if (!videoLoader.item)
            return;

        videoLoader.item.desiredPlaying = root.activePlayback;
        videoLoader.item.fillMode = root.videoFillMode();
    }

    onActivePlaybackChanged: syncVideoProperties()
    onFillModeChanged: syncVideoProperties()

    QtObject {
        id: mediaState

        property string sourcePath: ""
        property string sourceUrl: ""
        property string mediaKind: "none"
        property bool ready: false
        property bool failed: false
    }

    readonly property rect viewport: {
        if (!root.videoOptions?.Panorama || Qt.application.screens.length < 2)
            return Qt.rect(0, 0, root.width, root.height);
        const screens = Qt.application.screens;
        const left = Math.min(...screens.map(s => s.virtualX));
        const top = Math.min(...screens.map(s => s.virtualY));
        const right = Math.max(...screens.map(s => s.virtualX + s.width));
        const bottom = Math.max(...screens.map(s => s.virtualY + s.height));
        return Qt.rect(left - root.Screen.virtualX, top - root.Screen.virtualY, right - left, bottom - top);
    }
    clip: !!root.videoOptions?.Panorama

    Image {
        id: image

        x: root.viewport.x
        y: root.viewport.y
        width: root.viewport.width
        height: root.viewport.height
        visible: mediaState.mediaKind === "image"
        fillMode: root.fillMode
        sourceSize: root.videoOptions?.Panorama
            ? Qt.size(width * root.Screen.devicePixelRatio, height * root.Screen.devicePixelRatio)
            : root.sourceSize
        asynchronous: true
        cache: false
        autoTransform: true
        smooth: true
        onStatusChanged: {
            if (status === Image.Ready) {
                mediaState.ready = true;
                root.readyForTransition();
            } else if (status === Image.Error) {
                mediaState.failed = true;
                root.loadFailed("image-load-error");
            }
        }
    }

    Loader {
        id: videoLoader

        anchors.fill: parent
        visible: mediaState.mediaKind === "video"
        active: false
        onStatusChanged: {
            if (status === Loader.Error)
                root.loadFailed("Qt Multimedia unavailable");
        }
        onLoaded: {
            root.syncVideoProperties();
            item.load(mediaState.sourceUrl);
        }
    }

    Connections {
        target: videoLoader.item
        enabled: videoLoader.item !== null

        function onLoadFailed(reason) {
            mediaState.failed = true;
            root.loadFailed(reason);
        }

        function onPlaybackEnded() {
            root.playbackEnded();
        }

        function onReadyForTransition() {
            mediaState.ready = true;
            root.readyForTransition();
        }
    }
}
