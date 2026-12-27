// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const ranges = {
    TransitionType: [0,21], TransitionDuration: [100,5000], RandomPool: [0,1048575],
    BezierX1: [0,1], BezierY1: [-4,4], BezierX2: [0,1], BezierY2: [-4,4],
    WipeAngle: [0,360], WaveAngle: [0,360], StripeAngle: [0,360],
    EdgeSoftness: [0,0.25], WaveAmplitude: [0,0.2], WaveFrequency: [2,100],
    OriginX: [0,1], OriginY: [0,1], StripeCount: [2,64], PixelSize: [0.05,0.8],
    IrisScale: [0.05,0.8], PortalTwist: [0,4]
};

function encode(settings) {
    const data = {version: 1, EasingMode: settings.cfg_EasingMode, OriginMode: settings.cfg_OriginMode};
    for (const key of Object.keys(ranges))
        data[key] = settings["cfg_" + key];
    return JSON.stringify(data);
}

function apply(settings, text) {
    let data;
    try { data = JSON.parse(text); } catch (error) { return false; }
    if (!data || data.version !== 1 || !["linear","quad","cubic","quart","quint","sine","expo","circ","custom"].includes(data.EasingMode)
        || !["random","center","custom","cursor"].includes(data.OriginMode))
        return false;
    for (const key of Object.keys(ranges)) {
        const value = data[key];
        if (!Number.isFinite(value) || value < ranges[key][0] || value > ranges[key][1])
            return false;
        if (["TransitionType","TransitionDuration","RandomPool","StripeCount"].includes(key) && !Number.isInteger(value))
            return false;
    }
    for (const key of Object.keys(ranges).concat(["EasingMode","OriginMode"]))
        settings["cfg_" + key] = data[key];
    return true;
}
