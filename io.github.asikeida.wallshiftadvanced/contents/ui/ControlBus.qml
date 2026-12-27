// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: control
    property string outputName: ""
    property bool locked: false
    DBus.SignalWatcher {
        enabled: true
        busType: DBus.BusType.Session
        service: "org.freedesktop.ScreenSaver"
        path: "/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"
        signal dbusActiveChanged(active: bool)
        onDbusActiveChanged: active => control.locked = active
    }
    property var dispatch
    DBus.SignalWatcher {
        enabled: true
        busType: DBus.BusType.Session
        service: "org.asikeida.WallShift"
        path: "/org/asikeida/WallShift"
        iface: "org.asikeida.WallShift"
        signal dbusCommand(action: string, output: string, value: string)
        onDbusCommand: (action, output, value) => {
            if (output !== "all" && output !== control.outputName)
                return;
            const result = control.dispatch(action, value);
            DBus.SessionBus.asyncCall({
                service: service, path: path, iface: iface, member: "Reply",
                arguments: [control.outputName, String(result || "")]
            });
        }
    }
}
