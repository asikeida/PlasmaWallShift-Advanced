#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/tests"
cp tests/tst_media.qml "$tmp/tests/"
ln -s "$PWD/io.github.asikeida.wallshiftadvanced" "$tmp/"
for img in a:red b:green c:blue; do
    ffmpeg -loglevel error -f lavfi -i "color=${img#*:}:s=320x180" -frames:v 1 -threads 1 "$tmp/tests/${img%:*}.png"
done
ffmpeg -loglevel error -f lavfi -i testsrc2=size=320x180:rate=24 -t 4 -c:v mpeg4 "$tmp/tests/clip.mp4"
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input "$tmp/tests"
