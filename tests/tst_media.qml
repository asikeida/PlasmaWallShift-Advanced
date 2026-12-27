// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../io.github.asikeida.wallshiftadvanced/contents/ui" as UI

TestCase {
    name: "Media"
    when: windowShown
    width: 320
    height: 180
    UI.PowerPolicy { id: power; checkWindows: true }
    UI.WallpaperTransition {
        id: media
        anchors.fill: parent
        transitionDuration: 200
        videoOptions: ({"VideoSpeed":150,"VideoStart":1,"VideoLength":1,"VideoVolume":0})
    }
    SignalSpy { id: ready; target: media; signalName: "imageReady" }
    SignalSpy { id: ended; target: media; signalName: "playbackEnded" }

    function entry(name) {
        return {path: name, url: Qt.resolvedUrl(name).toString(), kind: name.endsWith(".mp4") ? "video" : "image"};
    }
    function test_queue() {
        media.setMedia(entry("a.png"), true)
        tryCompare(ready, "count", 1)
        media.setMedia(entry("b.png"), false)
        verify(media.busy)
        compare(media.currentPath, "a.png")
        media.setMedia(entry("c.png"), false)
        tryCompare(media, "currentPath", "c.png")
        tryCompare(media, "busy", false)
        compare(ready.count, 3)
    }
    function test_video() {
        ready.clear()
        media.setMedia(entry("clip.mp4"), true)
        tryCompare(ready, "count", 1, 5000)
        tryCompare(ended, "count", 1, 4000)
        media.restartActiveVideo()
        tryCompare(ended, "count", 2, 4000)
    }
}
