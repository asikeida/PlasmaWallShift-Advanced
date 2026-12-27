#version 310 es
// SPDX-License-Identifier: GPL-3.0-or-later

precision highp float;

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D to;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float effect;
    vec2 screenSize;
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
               mix(hash(i+vec2(0,1)), hash(i+vec2(1)), f.x), f.y);
}

vec4 blend(vec2 p, float u) {
    return mix(texture(source,p), texture(to,p), u);
}

void main() {
    vec2 p = qt_TexCoord0;
    float u = clamp(t,0.0,1.0);
    float pulse = 4.0*u*(1.0-u);
    vec2 aspect = screenSize / screenSize.y;
    vec2 d = (p-0.5)*aspect;
    float r = length(d);
    vec4 c;
    int mode = int(effect);
    if (mode == 12) {
        vec2 wobble = vec2(sin(p.y*17.0+u*6.28),cos(p.x*14.0-u*5.0));
        c = blend(p + pulse*0.045*wobble, u);
    } else if (mode == 13) {
        c = blend(p + pulse*0.035*sin(r*42.0-u*14.0)*d/(0.1+r)/aspect, u);
    } else if (mode == 14) {
        vec2 cell = fract(d*16.0)-0.5;
        c = blend(p + pulse*cell*0.09/aspect,u);
    } else if (mode == 15) {
        c = vec4(0);
        float total = 0.0;
        for (int x=-2; x<=2; x++) for (int y=-2; y<=2; y++) {
            vec2 offset = vec2(float(x),float(y));
            float w = exp(-0.5*dot(offset,offset));
            c += w*blend(p+offset*pulse*4.0/screenSize,u);
            total += w;
        }
        c /= total;
    } else if (mode == 16) {
        c = vec4(0);
        for (int i=0; i<9; ++i)
            c += blend(p-(p-0.5)*float(i)*0.025*pulse,u)/9.0;
    } else if (mode == 17) {
        vec2 grid = d*10.0;
        float best = 5.0, seed = 0.0;
        for (int x=-1; x<=1; x++) for (int y=-1; y<=1; y++) {
            vec2 id = floor(grid)+vec2(float(x),float(y));
            float dist = length(id+vec2(hash(id),hash(id+31.0))-grid);
            if (dist < best) { best=dist; seed=hash(id+7.0); }
        }
        c = blend(p,smoothstep(seed-0.1,seed+0.1,u*1.2-0.1));
    } else if (mode == 18) {
        float n = noise(d*85.0);
        c = blend(p,smoothstep(n-0.08,n+0.08,u*1.16-0.08));
    } else if (mode == 19) {
        vec2 offset = vec2(pulse*0.018,0.0);
        c = blend(p,u);
        c.r = blend(p+offset,u).r;
        c.b = blend(p-offset,u).b;
    } else if (mode == 20) {
        p.x += u;
        c = p.x < 1.0 ? texture(source,p) : texture(to,p-vec2(1,0));
    } else {
        float n = noise(d*8.0)*0.2 + noise(d*43.0)*0.07;
        float edge = u*(length(aspect)*0.5+0.36)-0.04;
        c = blend(p,1.0-smoothstep(edge-0.03,edge+0.03,r+n));
    }
    fragColor = c*qt_Opacity;
}
