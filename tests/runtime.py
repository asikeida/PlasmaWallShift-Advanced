# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise real QML rotation with a stand-in for Plasma's configuration map."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

with tempfile.TemporaryDirectory() as tmp:
    base = Path(tmp)
    plugin = Path("io.github.asikeida.wallshiftadvanced/contents")
    ui = base / "ui"
    shutil.copytree(plugin / "ui", ui)
    images = base / "images"
    images.mkdir()
    for name, color in zip("abc", ["red","blue","green"]):
        subprocess.run(["ffmpeg","-loglevel","error","-f","lavfi","-i",f"color={color}:s=64x64",
                        "-frames:v","1","-threads","1",str(images / (name+".png"))],check=True)
    cfg = {}
    for entry in ET.parse(plugin / "config/main.xml").findall(".//{*}entry"):
        value = entry.findtext("{*}default") or ""
        cfg[entry.get("name")] = value if entry.get("type") in ("String","Color") else json.loads(value)
    cfg.update(WallpaperPaths=str(images),TransitionDuration=250)
    source = (ui / "main.qml").read_text().replace("WallpaperItem {", """Item {
    property list<QtObject> contextualActions
    property var configuration: {
        const cfg = %s;
        cfg.writeConfig = function() {};
        return cfg;
    }
    function i18nd(domain, text) { return text; }
""" % json.dumps(cfg))
    source = source.replace("target: root.configuration","target: null").replace('source: "ControlBus.qml"', 'source: ""')
    source = source.replace('executable.connectSource("gio trash -- " + root.shellQuote(root.trashTarget));', 'throw new Error("unexpected trash");')
    assert "gio trash" not in source
    (ui / "MockWallpaper.qml").write_text(source)
    config = (ui / "config.qml").read_text().replace("    id: root", "    id: root\n    function i18nd(domain, message, value, count) { return message; }", 1)
    (ui / "MockSettings.qml").write_text(config)
    (base / "tst_runtime.qml").write_text('''
import QtQuick
import QtTest
import "ui" as UI
TestCase {
    name: "Runtime"
    when: windowShown
    UI.MockSettings { width: 1024; height: 740; cfg_IncludeVideos: true; cfg_TransitionType: 7 }
    UI.MockWallpaper { id: w; width: 320; height: 180 }
    function test_rotation() {
        tryVerify(() => w.settled)
        verify(w.confirmedPath.endsWith("/a.png"))
        w.rotateNext(false)
        verify(!w.settled)
        w.trashCurrentMedia()
        compare(w.trashTarget, "")
        verify(w.configuration.CurrentMedia.endsWith("/a.png"))
        tryVerify(() => w.settled)
        verify(w.configuration.CurrentMedia.endsWith("/b.png"))
        w.control("pause", "")
        verify(w.paused)
        w.control("resume", "")
        verify(!w.paused)
        w.toggleFavorite()
        compare(w.favorites[0], w.confirmedPath)
        w.previous()
        tryVerify(() => w.settled && w.confirmedPath.endsWith("/a.png"))
        w.nextFavorite()
        tryVerify(() => w.settled && w.confirmedPath.endsWith("/b.png"))
    }
}
''')
    subprocess.run(["/usr/lib/qt6/bin/qmltestrunner","-input",tmp],check=True,
                   env=dict(os.environ,QT_QPA_PLATFORM="offscreen"),timeout=12)
