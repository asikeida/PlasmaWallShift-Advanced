// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import org.kde.taskmanager as Tasks
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: policy
    property bool checkWindows: false
    property bool checkBattery: false
    readonly property bool suspended: (checkBattery && !!power.properties?.OnBattery) || (checkWindows && covered)
    property bool covered: false

    DBus.Properties {
        id: power
        busType: DBus.BusType.System
        service: "org.freedesktop.UPower"
        path: "/org/freedesktop/UPower"
        iface: "org.freedesktop.UPower"
    }

    Tasks.VirtualDesktopInfo { id: desktops }
    Tasks.ActivityInfo { id: activities }
    Tasks.TasksModel {
        id: windows
        groupMode: Tasks.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
        filterByActivity: true
        activity: activities.currentActivity
        screenGeometry: Qt.rect(Screen.virtualX, Screen.virtualY, Screen.width, Screen.height)
        filterByScreen: true
    }

    function refresh() {
        for (let i = 0; i < watchers.count; ++i) {
            if (watchers.objectAt(i)?.blocks) {
                covered = true;
                return;
            }
        }
        covered = false;
    }

    Instantiator {
        id: watchers
        active: policy.checkWindows
        model: windows
        delegate: QtObject {
            required property var model
            readonly property bool blocks: !!model.IsWindow && !model.IsMinimized && (model.IsFullScreen || model.IsMaximized)
            onBlocksChanged: Qt.callLater(policy.refresh)
        }
        onObjectAdded: Qt.callLater(policy.refresh)
        onObjectRemoved: Qt.callLater(policy.refresh)
    }
}
