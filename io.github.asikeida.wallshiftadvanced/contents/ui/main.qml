/*
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import Qt.labs.folderlistmodel
import QtCore
import org.kde.kirigami as Kirigami
import "Playlist.js" as Playlist
import QtQuick
import QtQuick.Window
import "MediaUtils.js" as MediaUtils
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    property var mediaItems: []
    property bool mediaLoading: false
    property string confirmedPath: ""
    property string trashTarget: ""
    property bool paused: false
    property var recent: Playlist.read(root.configuration.RecentPaths)
    property var favorites: Playlist.read(root.configuration.FavoritePaths)
    readonly property bool settled: !mediaLoading && !!confirmedPath && confirmedPath === visibleMedia
        && !wallpaperMedia.busy && !cursorLookupRunning && !trashTarget
        && confirmedPath === wallpaperMedia.currentPath && visibleMediaIndex >= 0
    property var scanFolders: []
    property string visibleMedia: root.configuration.CurrentMedia || root.configuration.CurrentImage
    property var failedMediaPaths: ({})
    property string statusText: ""
    property var pendingCursorEntry: null
    property bool cursorLookupRunning: false
    property bool nextTriggerWatcherReady: false
    readonly property int visibleMediaIndex: root.indexOfMedia(root.visibleMedia)
    readonly property string visibleMediaKind: visibleMediaIndex >= 0 ? root.mediaItems[visibleMediaIndex].kind : "none"
    readonly property string cursorLookupCommand: "kdotool getmouselocation --shell"
    property var zhText: ({
        "Trash failed": "移到回收站失败",
        "Previous wallpaper": "上一张壁纸",
        "Pause": "暂停播放",
        "Resume": "继续播放",
        "Favorite": "收藏",
        "Unfavorite": "取消收藏",
        "Next favorite": "下一张收藏",
        "Show in folder": "在文件夹中显示",
        "Copy path": "复制路径",
        "Move to Trash": "移到回收站",
        "Next Wallpaper": "下一张壁纸",
        "No playable media": "没有可播放的媒体",
        "Open Current Media": "打开当前媒体"
    })

    function uiText(message) {
        var translated = i18nd("plasma_wallpaper_io.github.asikeida.wallshiftadvanced", message);
        if (Qt.locale().name.indexOf("zh") === 0 && zhText[message])
            translated = zhText[message];

        return translated;
    }

    function folderPaths() {
        var seen = {
        };
        return String(root.configuration.WallpaperPaths || "").split(/\r?\n/).map(function(path) {
            return String(path || "").trim();
        }).filter(function(path) {
            if (path.length === 0 || seen[path])
                return false;

            seen[path] = true;
            return true;
        });
    }

    function pathToUrl(path) {
        if (!path || path.length === 0)
            return "";

        if (String(path).indexOf("file://") === 0)
            return path;

        return "file://" + String(path).split("/").map(function(part) {
            return encodeURIComponent(part);
        }).join("/");
    }

    function normalizePath(path) {
        var text = String(path || "");
        if (text.indexOf("file://") === 0)
            return decodeURIComponent(text.substring(7));

        return text;
    }

    function shellQuote(value) {
        return "'" + String(value || "").replace(/'/g, "'\\''") + "'";
    }

    function resetScanFolders() {
        root.scanFolders = root.folderPaths();
        root.failedMediaPaths = {};
        root.statusText = "";
        rebuildTimer.restart();
    }

    function screenWidth() {
        return Math.max(1, Math.round(root.width * Screen.devicePixelRatio));
    }

    function screenHeight() {
        return Math.max(1, Math.round(root.height * Screen.devicePixelRatio));
    }

    function updateSourceSize() {
        if (root.configuration.FillMode === Image.Tile)
            wallpaperMedia.sourceSize = Qt.size(0, 0);
        else
            wallpaperMedia.sourceSize = Qt.size(root.screenWidth(), root.screenHeight());
    }

    function fileModifiedMs(value) {
        var date = new Date(value);
        var time = date.getTime();
        return isNaN(time) ? 0 : time;
    }

    function folderScanSettled() {
        if (folderModels.count !== root.scanFolders.length)
            return false;

        for (let i = 0; i < folderModels.count; i++) {
            let model = folderModels.objectAt(i);
            if (!model || model.status === FolderListModel.Null || model.status === FolderListModel.Loading)
                return false;
        }
        return true;
    }

    function rebuildMedia() {
        if (!root.folderScanSettled())
            return;

        var found = [];
        var seen = {
        };
        var folderSeen = {
        };
        var folders = root.scanFolders.slice();
        var addedFolder = false;
        for (let f = 0; f < folders.length; f++) {
            folderSeen[folders[f]] = true;
        }
        for (let i = 0; i < folderModels.count; i++) {
            let model = folderModels.objectAt(i);
            if (!model)
                continue;

            for (let j = 0; j < model.count; j++) {
                let path = root.normalizePath(model.get(j, "filePath"));
                if (!path || seen[path])
                    continue;

                if (model.get(j, "fileIsDir")) {
                    if (!folderSeen[path] && folders.length < 1024 && path.split("/").length < 48) {
                        folderSeen[path] = true;
                        folders.push(path);
                        addedFolder = true;
                    }
                    continue;
                }
                if (!MediaUtils.isSupportedPath(path, root.configuration.IncludeImages, root.configuration.IncludeVideos))
                    continue;

                seen[path] = true;
                found.push(MediaUtils.makeEntry(path, String(model.get(j, "fileName") || path), root.fileModifiedMs(model.get(j, "fileModified")), root.pathToUrl(path)));
            }
        }
        if (addedFolder) {
            root.scanFolders = folders;
            return;
        }
        var mode = String(root.configuration.RotationMode || "name_asc");
        if (mode === "mtime_desc")
            found.sort(function(a, b) {
            return b.modified - a.modified || a.name.localeCompare(b.name);
        });
        else if (mode === "mtime_asc")
            found.sort(function(a, b) {
            return a.modified - b.modified || a.name.localeCompare(b.name);
        });
        else
            found.sort(function(a, b) {
            return a.name.localeCompare(b.name) || a.path.localeCompare(b.path);
        });
        root.mediaItems = found;
        const failed = {};
        for (const entry of found) {
            if (root.failedMediaPaths[entry.path] === entry.modified)
                failed[entry.path] = entry.modified;
        }
        root.failedMediaPaths = failed;
        if (root.indexOfMedia(root.visibleMedia) >= 0 && wallpaperMedia.currentPath && (root.confirmedPath || wallpaperMedia.busy) && !root.statusText)
            return;
        root.cancelCursorLookup();
        root.showConfiguredOrFirstMedia();
    }

    function showConfiguredOrFirstMedia() {
        if (root.mediaItems.length === 0) {
            root.confirmedPath = "";
            root.visibleMedia = "";
            root.configuration.CurrentImage = "";
            root.configuration.CurrentMedia = "";
            root.configuration.CurrentIndex = -1;
            root.configuration.writeConfig();
            wallpaperMedia.setMedia(null, true);
            return ;
        }
        var current = root.normalizePath(root.configuration.CurrentMedia || root.configuration.CurrentImage);
        var index = root.indexOfMedia(current);
        if (index < 0) {
            index = 0;
            current = root.mediaItems[index].path;
        }
        root.showMedia(index, true);
    }

    function indexOfMedia(path) {
        for (let i = 0; i < root.mediaItems.length; i++) {
            if (root.mediaItems[i].path === path)
                return i;

        }
        return -1;
    }

    function playablePaths() {
        return root.mediaItems.filter(e => root.failedMediaPaths[e.path] === undefined).map(e => e.path);
    }

    function nextIndex() {
        if (!root.mediaItems.length)
            return -1;
        if (root.configuration.RotationMode === "random")
            return root.indexOfMedia(Playlist.pick(root.playablePaths(), Playlist.read(root.configuration.CyclePaths), root.visibleMedia));
        var start = Math.max(0, root.indexOfMedia(root.visibleMedia));
        for (let offset = 1; offset <= root.mediaItems.length; ++offset) {
            let candidate = (start + offset) % root.mediaItems.length;
            if (root.failedMediaPaths[root.mediaItems[candidate].path] === undefined)
                return candidate;
        }
        return -1;
    }

    function randomTransitionOrigin() {
        var margin = 0.15;
        var span = 1 - margin * 2;
        return Qt.point(margin + Math.random() * span, margin + Math.random() * span);
    }

    function configuredTransitionOrigin() {
        var mode = String(root.configuration.OriginMode || "random");
        if (mode === "center")
            return Qt.point(0.5, 0.5);

        if (mode === "custom")
            return Qt.point(Math.max(0, Math.min(1, root.configuration.OriginX)), Math.max(0, Math.min(1, root.configuration.OriginY)));

        if (mode === "cursor")
            return Qt.point(0.5, 0.5);

        return root.randomTransitionOrigin();
    }

    function transitionUsesOrigin() {
        var type = Number(root.configuration.TransitionType);
        return type === 5 || type === 6 || type === 7 || type === 10 || type === 11;
    }

    function normalizedCursorOrigin(output) {
        var text = String(output || "");
        var xMatch = text.match(/^X=(-?[0-9]+(?:\.[0-9]+)?)$/m);
        var yMatch = text.match(/^Y=(-?[0-9]+(?:\.[0-9]+)?)$/m);
        if (!xMatch || !yMatch)
            return Qt.point(0.5, 0.5);

        var globalX = Number(xMatch[1]);
        var globalY = Number(yMatch[1]);
        var virtualX = Number(Screen.virtualX);
        var virtualY = Number(Screen.virtualY);
        if (!isFinite(globalX) || !isFinite(globalY))
            return Qt.point(0.5, 0.5);

        if (!isFinite(virtualX))
            virtualX = 0;

        if (!isFinite(virtualY))
            virtualY = 0;

        var normalizedX = (globalX - virtualX) / Math.max(1, root.width);
        var normalizedY = (globalY - virtualY) / Math.max(1, root.height);
        return Qt.point(Math.max(0, Math.min(1, normalizedX)), Math.max(0, Math.min(1, normalizedY)));
    }

    function cancelCursorLookup() {
        root.pendingCursorEntry = null;
        if (!root.cursorLookupRunning)
            return ;

        cursorExecutable.disconnectSource(root.cursorLookupCommand);
        root.cursorLookupRunning = false;
        cursorLookupTimeout.stop();
    }

    function requestCursorTransition(entry) {
        root.pendingCursorEntry = entry;
        if (root.cursorLookupRunning)
            return ;

        root.cursorLookupRunning = true;
        cursorLookupTimeout.restart();
        cursorExecutable.connectSource(root.cursorLookupCommand);
    }

    function showMedia(index, immediate) {
        if (index < 0 || index >= root.mediaItems.length)
            return ;

        var entry = root.mediaItems[index];
        var path = entry.path;
        root.mediaLoading = immediate || !wallpaperMedia.currentPath;
        root.visibleMedia = path;
        root.updateSourceSize();
        var useCursor = !immediate && root.transitionUsesOrigin() && String(root.configuration.OriginMode || "") === "cursor";
        if (useCursor) {
            root.requestCursorTransition(entry);
            return ;
        }
        root.cancelCursorLookup();
        wallpaperMedia.transitionOrigin = immediate ? Qt.point(0.5, 0.5) : root.configuredTransitionOrigin();
        wallpaperMedia.setMedia(entry, immediate || false);
    }

    function rotateNext(immediate) {
        root.showMedia(root.nextIndex(), immediate || false);
    }

    property string previousTarget: ""
    property int plays: 0
    function advanceAfterPlayback() {
        if (root.visibleMedia !== wallpaperMedia.currentPath)
            return;
        if (++root.plays < root.configuration.VideoLoops) {
            wallpaperMedia.restartActiveVideo();
            return;
        }
        root.plays = 0;
        var index = root.nextIndex();
        if (index < 0)
            return;

        if (root.mediaItems[index].path === wallpaperMedia.currentPath)
            wallpaperMedia.restartActiveVideo();
        else
            root.showMedia(index, false);
    }

    function commitMedia() {
        const path = wallpaperMedia.currentPath;
        const index = root.indexOfMedia(path);
        if (index < 0)
            return;
        root.mediaLoading = false;
        root.statusText = "";
        const cfg = root.configuration;
        if (root.previousTarget === path)
            cfg.RecentPaths = JSON.stringify(root.recent.slice(root.recent.indexOf(path) + 1));
        else if (root.confirmedPath && root.confirmedPath !== path)
            cfg.RecentPaths = JSON.stringify(Playlist.remember(root.recent, root.confirmedPath, 50));
        root.recent = Playlist.read(cfg.RecentPaths);
        root.previousTarget = "";
        root.plays = 0;
        const changed = root.confirmedPath !== path;
        root.confirmedPath = path;
        if (changed && cfg.RunHook) {
            const script = StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.config/wallshift/on-change";
            utility.connectSource(root.shellQuote(script) + " " + root.shellQuote(path) + " " + root.shellQuote(root.Screen.name));
        }
        cfg.CurrentMedia = path;
        cfg.CurrentIndex = index;
        if (root.mediaItems[index].kind === "image")
            cfg.CurrentImage = path;
        if (cfg.RotationMode === "random")
            cfg.CyclePaths = JSON.stringify(Playlist.mark(root.playablePaths(), Playlist.read(cfg.CyclePaths), path));
        cfg.writeConfig();
        if (rotateTimer.running)
            rotateTimer.restart();
    }

    function previous() {
        const path = root.recent.find(p => root.indexOfMedia(p) >= 0 && p !== root.confirmedPath && root.failedMediaPaths[p] === undefined);
        if (!path)
            return;
        root.previousTarget = path;
        root.showMedia(root.indexOfMedia(path), false);
    }

    function toggleFavorite() {
        const path = root.confirmedPath;
        root.configuration.FavoritePaths = JSON.stringify(root.favorites.includes(path)
            ? root.favorites.filter(p => p !== path) : [path].concat(root.favorites));
        root.favorites = Playlist.read(root.configuration.FavoritePaths);
        root.configuration.writeConfig();
    }

    function trashCurrentMedia() {
        if (!root.settled)
            return;
        root.trashTarget = root.confirmedPath;
        executable.connectSource("gio trash -- " + root.shellQuote(root.trashTarget));
    }

    function handleMediaError(path, reason) {
        const index = root.indexOfMedia(path);
        if (index < 0)
            return;
        root.mediaLoading = false;
        root.failedMediaPaths[path] = root.mediaItems[index].modified;
        if (!root.playablePaths().length) {
            root.confirmedPath = "";
            root.statusText = root.uiText("No playable media") + "\n" + reason;
            return;
        }
        Qt.callLater(function() {
            if (path === root.visibleMedia)
                root.rotateNext(true);
        });
    }

    Component.onCompleted: {
        root.updateSourceSize();
        root.resetScanFolders();
    }
    function control(action, value) {
        switch (action) {
        case "current": return root.confirmedPath;
        case "history": return JSON.stringify(root.recent);
        case "favorites": return JSON.stringify(root.favorites);
        case "next": root.rotateNext(false); break;
        case "previous": if (root.settled) root.previous(); break;
        case "pause": root.paused = true; break;
        case "resume": root.paused = false; break;
        case "favorite": if (root.settled) root.toggleFavorite(); break;
        case "reload": root.resetScanFolders(); break;
        case "random":
            root.showMedia(root.indexOfMedia(Playlist.pick(root.playablePaths(), [], root.visibleMedia)), false);
            break;
        case "spread": {
            const screens = Qt.application.screens.map(s => s.name).sort();
            const paths = root.playablePaths().sort();
            if (paths.length) {
                const index = (Math.max(0, screens.indexOf(root.Screen.name)) + Number(value || 0)) % paths.length;
                root.showMedia(root.indexOfMedia(paths[index]), false);
            }
            break;
        }
        case "show":
        case "sync":
            if (root.indexOfMedia(value) < 0)
                return "missing";
            root.showMedia(root.indexOfMedia(value), false);
            break;
        }
        return "";
    }

    Loader {
        id: controlLoader
        source: "ControlBus.qml"
        onLoaded: {
            item.outputName = Qt.binding(() => root.Screen.name);
            item.dispatch = root.control;
        }
    }

    Kirigami.ImageColors {
        id: colors
        source: root.configuration.AutoAccent && MediaUtils.kindForPath(root.confirmedPath) === "image"
            ? root.pathToUrl(root.confirmedPath) : ""
        onPaletteChanged: {
            if (root.configuration.AutoAccent && source && palette.length > 0)
                accentDelay.restart();
        }
    }

    Timer {
        id: accentDelay
        interval: 500
        onTriggered: {
            const color = String(colors.highlight);
            if (root.settled && root.configuration.AutoAccent && colors.source && /^#[0-9a-f]{6}$/i.test(color))
                utility.connectSource("plasma-apply-colorscheme --accent-color " + root.shellQuote(color));
        }
    }

    function nextFavorite() {
        const list = root.favorites.filter(p => root.indexOfMedia(p) >= 0 && root.failedMediaPaths[p] === undefined);
        if (list.length)
            root.showMedia(root.indexOfMedia(list[(list.indexOf(root.confirmedPath) + 1) % list.length]), false);
    }

    TextInput { id: clipboardField; visible: false }
    Plasma5Support.DataSource {
        id: utility
        engine: "executable"
        onNewData: function(source) { utility.disconnectSource(source); }
    }

    contextualActions: [
        PlasmaCore.Action {
            text: root.uiText("Previous wallpaper")
            icon.name: "go-previous"
            enabled: root.settled && root.recent.length > 0
            onTriggered: { root.previous() }
        },
        PlasmaCore.Action {
            text: root.uiText(root.paused ? "Resume" : "Pause")
            icon.name: "media-playback-pause"
            enabled: true
            onTriggered: { root.paused = !root.paused }
        },
        PlasmaCore.Action {
            text: root.uiText(root.favorites.includes(root.confirmedPath) ? "Unfavorite" : "Favorite")
            icon.name: "rating"
            enabled: root.settled
            onTriggered: { root.toggleFavorite() }
        },
        PlasmaCore.Action {
            text: root.uiText("Next favorite")
            icon.name: "starred"
            enabled: root.favorites.length > 0
            onTriggered: { root.nextFavorite() }
        },
        PlasmaCore.Action {
            text: root.uiText("Show in folder")
            icon.name: "folder-open"
            enabled: root.settled
            onTriggered: { utility.connectSource("dolphin --select " + root.shellQuote(root.confirmedPath)) }
        },
        PlasmaCore.Action {
            text: root.uiText("Copy path")
            icon.name: "edit-copy"
            enabled: root.settled
            onTriggered: { clipboardField.text = root.confirmedPath; clipboardField.selectAll(); clipboardField.copy() }
        },

        PlasmaCore.Action {
            text: root.uiText("Next Wallpaper")
            icon.name: "view-refresh"
            enabled: root.mediaItems.length > 1
            onTriggered: root.rotateNext(false)
        },
        PlasmaCore.Action {
            text: root.uiText("Open Current Media")
            icon.name: "document-open"
            enabled: root.settled
            onTriggered: Qt.openUrlExternally(root.pathToUrl(root.confirmedPath))
        },
        PlasmaCore.Action {
            text: root.uiText("Move to Trash")
            icon.name: "user-trash"
            enabled: root.settled
            onTriggered: root.trashCurrentMedia()
        }
    ]

    Timer {
        id: rebuildTimer

        interval: 100
        repeat: false
        onTriggered: root.rebuildMedia()
    }

    Timer {
        id: rotateTimer

        interval: Math.max(1, root.configuration.RotateSeconds || 1800) * 1000
        repeat: true
        running: root.settled && !root.paused && root.mediaItems.length > 1 && root.visibleMediaKind !== "video"
        onTriggered: root.rotateNext(false)
    }

    Timer {
        id: cursorLookupTimeout

        interval: 1500
        repeat: false
        onTriggered: {
            cursorExecutable.disconnectSource(root.cursorLookupCommand);
            root.cursorLookupRunning = false;
            let pendingEntry = root.pendingCursorEntry;
            root.pendingCursorEntry = null;
            if (!pendingEntry)
                return ;

            wallpaperMedia.transitionOrigin = Qt.point(0.5, 0.5);
            wallpaperMedia.setMedia(pendingEntry, false);
        }
    }

    Instantiator {
        id: folderModels

        model: root.scanFolders
        onObjectAdded: rebuildTimer.restart()
        onObjectRemoved: rebuildTimer.restart()

        delegate: FolderListModel {
            folder: root.pathToUrl(modelData)
            nameFilters: MediaUtils.nameFilters(root.configuration.IncludeImages, root.configuration.IncludeVideos)
            showDirs: true
            showFiles: true
            showHidden: false
            sortField: FolderListModel.Name
            onCountChanged: rebuildTimer.restart()
            onStatusChanged: rebuildTimer.restart()
        }

    }

    Connections {
        function onWallpaperPathsChanged() {
            root.resetScanFolders();
        }

        function onRotationModeChanged() {
            rebuildTimer.restart();
        }

        function onFillModeChanged() {
            root.updateSourceSize();
            if (root.visibleMediaIndex >= 0)
                root.showMedia(root.visibleMediaIndex, true);

        }

        function onIncludeImagesChanged() {
            root.resetScanFolders();
        }

        function onIncludeVideosChanged() {
            root.resetScanFolders();
        }

        function onRotateSecondsChanged() {
            if (rotateTimer.running) rotateTimer.restart();
        }

        target: root.configuration as QtObject
    }

    FolderListModel {
        id: nextTriggerModel

        folder: root.pathToUrl(StandardPaths.writableLocation(StandardPaths.RuntimeLocation))
        nameFilters: ["wallshift-advanced-next-*"]
        showDirs: false
        showFiles: true
        showHidden: true
    }

    Instantiator {
        model: nextTriggerModel
        onObjectAdded: function(index, object) {
            if (root.nextTriggerWatcherReady && root.mediaItems.length > 1)
                root.rotateNext(false);
        }

        delegate: QtObject {}
    }

    Timer {
        interval: 1000
        running: true
        repeat: false
        onTriggered: root.nextTriggerWatcherReady = true
    }

    Rectangle {
        anchors.fill: parent
        color: root.configuration.Color
    }

    Plasma5Support.DataSource {
        id: executable

        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            executable.disconnectSource(source);
            root.trashTarget = "";
            if (data["exit code"] === 0 && data["exit status"] === 0)
                root.resetScanFolders();
            else
                root.statusText = root.uiText("Trash failed") + " " + (data.stderr || "");
        }
    }

    Plasma5Support.DataSource {
        id: cursorExecutable

        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            cursorExecutable.disconnectSource(source);
            root.cursorLookupRunning = false;
            cursorLookupTimeout.stop();
            let pendingEntry = root.pendingCursorEntry;
            root.pendingCursorEntry = null;
            if (!pendingEntry)
                return ;

            let mode = String(root.configuration.OriginMode || "");
            wallpaperMedia.transitionOrigin = mode === "cursor" ? root.normalizedCursorOrigin(data && data["stdout"] ? data["stdout"] : "") : root.configuredTransitionOrigin();
            wallpaperMedia.setMedia(pendingEntry, false);
        }
    }

    Loader {
        id: powerPolicy
        active: root.visibleMediaKind === "video" && (root.configuration.PauseCovered || root.configuration.PauseBattery)
        source: "PowerPolicy.qml"
        onLoaded: {
            item.checkWindows = Qt.binding(() => root.configuration.PauseCovered);
            item.checkBattery = Qt.binding(() => root.configuration.PauseBattery);
        }
    }

    WallpaperTransition {
        id: wallpaperMedia

        anchors.fill: parent
        z: 1
        videoOptions: root.configuration
        playbackEnabled: root.visible && !root.paused && !powerPolicy.item?.suspended && !controlLoader.item?.locked
        fillMode: root.configuration.FillMode
        transitionType: root.configuration.TransitionType
        transitionDuration: root.configuration.TransitionDuration
        wipeAngle: root.configuration.WipeAngle
        waveAngle: root.configuration.WaveAngle
        easingMode: root.configuration.EasingMode
        bezierX1: root.configuration.BezierX1
        bezierY1: root.configuration.BezierY1
        bezierX2: root.configuration.BezierX2
        bezierY2: root.configuration.BezierY2
        edgeSoftness: root.configuration.EdgeSoftness
        waveAmplitude: root.configuration.WaveAmplitude
        waveFrequency: root.configuration.WaveFrequency
        stripeCount: root.configuration.StripeCount
        stripeAngle: root.configuration.StripeAngle
        pixelSize: root.configuration.PixelSize
        irisScale: root.configuration.IrisScale
        portalTwist: root.configuration.PortalTwist
        randomPool: root.configuration.RandomPool
        onMediaError: function(path, reason) {
            root.handleMediaError(path, reason);
        }
        onImageReady: root.commitMedia()
        onPlaybackEnded: root.advanceAfterPlayback()
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.8, 640)
        z: 2
        visible: root.statusText.length > 0
        text: root.statusText
        color: "white"
        style: Text.Outline
        styleColor: "black"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

}
