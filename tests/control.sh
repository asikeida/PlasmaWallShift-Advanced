#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
export QT_QPA_PLATFORM=offscreen
dbus-run-session -- sh -ec '
    /usr/lib/qt6/bin/qmltestrunner -input tests/tst_control.qml &
    pid=$!
    sleep 0.6
    tools/wallshift current --screen DP-1 | grep -F "/test.jpg"
    wait "$pid"
'
