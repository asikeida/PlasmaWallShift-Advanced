// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../io.github.asikeida.wallshiftadvanced/contents/ui" as UI

TestCase {
    name: "Control"
    property string received: ""
    UI.ControlBus {
        outputName: "DP-1"
        dispatch: (action, value) => {
            received = action;
            return "/test.jpg";
        }
    }
    function test_reply() {
        tryCompare(this, "received", "current", 3000)
        wait(200)
    }
}
