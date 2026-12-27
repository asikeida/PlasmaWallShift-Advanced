// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../io.github.asikeida.wallshiftadvanced/contents/ui/Presets.js" as Presets
import "../io.github.asikeida.wallshiftadvanced/contents/ui/Playlist.js" as Playlist
import "../io.github.asikeida.wallshiftadvanced/contents/ui" as UI

TestCase {
    name: "Playlist"
    UI.WallpaperTransition { id: transition }
    function test_initial() {
        compare(transition.currentPath, "")
        verify(!transition.busy)
    }
    function test_queue() {
        const paths = ["/a", "/b", "/c"]
        compare(Playlist.pick(paths, ["/a","/b"], "/b"), "/c")
        verify(Playlist.pick(paths, paths, "/a") !== "/a")
        compare(Playlist.mark(paths, paths, "/b"), ["/b"])
        compare(Playlist.pick([], [], ""), undefined)
        compare(Playlist.pick(["/a"], [], "/a"), "/a")
    }
    function test_presets() {
        const settings = {cfg_EasingMode: "custom", cfg_OriginMode: "random"}
        for (const key of Object.keys(Presets.ranges))
            settings["cfg_" + key] = Presets.ranges[key][0]
        const saved = Presets.encode(settings)
        settings.cfg_TransitionType = 21
        verify(!Presets.apply(settings, "{}"))
        compare(settings.cfg_TransitionType, 21)
        verify(Presets.apply(settings, saved))
        compare(settings.cfg_TransitionType, 0)
    }
    function test_history() {
        compare(Playlist.read("bad"), [])
        compare(Playlist.read('[null,1,"/好","relative"]'), ["/好"])
        compare(Playlist.remember(["/a","/b"], "/b", 2), ["/b","/a"])
    }
}
