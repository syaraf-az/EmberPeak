#include <metal_stdlib>
using namespace metal;

// Colours are authored directly in display space, the way a painter would pick them.

#ifndef SCENE
#define SCENE 0      // SceneKind in Scenes.swift; the renderer sets it
#endif

#define BRUSHED (SCENE == 1 || SCENE == 3 || SCENE == 4)      // brush strokes in the snow near us; the cave has too little snow to show them

// MARK: The colours of each scene

#if SCENE == 0       // dusk
constant float3 zenith = float3(0.115, 0.170, 0.400), upperSky = float3(0.255, 0.365, 0.660), lowerSky = float3(0.560, 0.620, 0.860), horizonC = float3(0.900, 0.760, 0.820);
constant float3 sunGlow = float3(1.000, 0.800, 0.640), streakC = float3(0.80, 0.80, 0.96), cloudLit = float3(0.96, 0.90, 0.97), cloudWarm = float3(1.0, 0.86, 0.78);
constant float3 cloudMid = float3(0.67, 0.70, 0.92), cloudDark = float3(0.53, 0.60, 0.86), exposeLo = float3(0.70, 0.74, 0.88), exposeHi = float3(1.02, 0.97, 0.97);
constant float3 hazeC = float3(0.50, 0.60, 0.88), seaDark = float3(0.43, 0.52, 0.81), seaMid = float3(0.62, 0.69, 0.93), seaLit = float3(0.99, 0.87, 0.88);
constant float3 snowLow = float3(0.92, 0.92, 1.0), snowHigh = float3(1.0, 0.885, 0.835), snowHalf = float3(0.60, 0.68, 0.93), snowShade = float3(0.41, 0.51, 0.82);
constant float3 rockLow = float3(0.56, 0.56, 0.72), rockHigh = float3(0.71, 0.58, 0.62), rockHalf = float3(0.35, 0.40, 0.62), rockShade = float3(0.25, 0.31, 0.53);
constant float3 ledgeUp = float3(0.60, 0.69, 0.95), ledgeSide = float3(0.38, 0.47, 0.78), ledgeSun = float3(0.10, 0.09, 0.05), shadeBase = float3(0.58, 0.60, 0.68);
constant float3 shadeSnow = float3(0.76, 0.77, 0.84), paintMax = float3(0.985, 0.93, 0.93), rimC = float3(0.30, 0.36, 0.55), pineDark = float3(0.095, 0.17, 0.27);
constant float3 pineMid = float3(0.17, 0.30, 0.38), pineTip = float3(0.24, 0.40, 0.46), stoneDark = float3(0.19, 0.22, 0.38), stoneLit = float3(0.36, 0.40, 0.60);
constant float3 dirtDark = float3(0.22, 0.20, 0.31), dirtLit = float3(0.30, 0.27, 0.38), farDim = float3(0.80, 0.86, 0.98), farLit = float3(1.42, 1.30, 1.18);
constant float glowK = 0.85, starsFrom = 0.86, streakK = 0.34, cloudHigh = 0.27, cloudK = 0.95, seaLevel = -150, fireK = 1.0;
#elif SCENE == 1       // sunrise
constant float3 zenith = float3(0.250, 0.330, 0.560), upperSky = float3(0.400, 0.470, 0.690), lowerSky = float3(0.860, 0.620, 0.610), horizonC = float3(1.000, 0.640, 0.420);
constant float3 sunGlow = float3(1.000, 0.700, 0.360), streakC = float3(0.98, 0.66, 0.48), cloudLit = float3(1.0, 0.74, 0.56), cloudWarm = float3(1.0, 0.66, 0.40);
constant float3 cloudMid = float3(0.60, 0.54, 0.70), cloudDark = float3(0.42, 0.46, 0.67), exposeLo = float3(0.80, 0.84, 0.95), exposeHi = float3(1.02, 0.98, 0.96);
constant float3 hazeC = float3(0.46, 0.58, 0.82), seaDark = float3(0.46, 0.57, 0.82), seaMid = float3(0.52, 0.63, 0.86), seaLit = float3(0.86, 0.74, 0.80);
constant float3 snowLow = float3(0.92, 0.84, 0.90), snowHigh = float3(1.0, 0.80, 0.66), snowHalf = float3(0.55, 0.67, 0.90), snowShade = float3(0.36, 0.48, 0.75);
constant float3 rockLow = float3(0.56, 0.52, 0.66), rockHigh = float3(0.74, 0.55, 0.55), rockHalf = float3(0.33, 0.40, 0.60), rockShade = float3(0.22, 0.29, 0.49);
constant float3 ledgeUp = float3(0.55, 0.66, 0.92), ledgeSide = float3(0.33, 0.44, 0.74), ledgeSun = float3(0.10, 0.07, 0.03), shadeBase = float3(0.52, 0.56, 0.66);
constant float3 shadeSnow = float3(0.70, 0.74, 0.84), paintMax = float3(0.985, 0.93, 0.90), rimC = float3(0.55, 0.40, 0.36), pineDark = float3(0.08, 0.14, 0.24);
constant float3 pineMid = float3(0.14, 0.24, 0.34), pineTip = float3(0.20, 0.33, 0.42), stoneDark = float3(0.17, 0.21, 0.36), stoneLit = float3(0.33, 0.38, 0.57);
constant float3 dirtDark = float3(0.20, 0.19, 0.30), dirtLit = float3(0.28, 0.26, 0.37), farDim = float3(0.66, 0.76, 0.94), farLit = float3(1.35, 1.12, 1.0);
constant float glowK = 0.62, starsFrom = 0.93, streakK = 0.0, cloudHigh = 0.10, cloudK = 0.70, seaLevel = -135, fireK = 1.0;
constant float2 skySun = float2(-0.168, 0.050);     // where the sky is brightest: azimuth, elevation
#elif SCENE == 2       // cave
constant float3 zenith = float3(0.125, 0.150, 0.330), upperSky = float3(0.215, 0.240, 0.430), lowerSky = float3(0.560, 0.440, 0.460), horizonC = float3(0.960, 0.700, 0.420);
constant float3 sunGlow = float3(1.000, 0.780, 0.420), streakC = float3(0.86, 0.40, 0.42), cloudLit = float3(1.0, 0.42, 0.38), cloudWarm = float3(1.0, 0.55, 0.34);
constant float3 cloudMid = float3(0.70, 0.31, 0.40), cloudDark = float3(0.33, 0.24, 0.40), exposeLo = float3(0.80, 0.80, 0.92), exposeHi = float3(1.03, 0.98, 0.94);
constant float3 hazeC = float3(0.55, 0.40, 0.56), seaDark = float3(0.43, 0.35, 0.63), seaMid = float3(0.70, 0.49, 0.67), seaLit = float3(1.0, 0.70, 0.58);
constant float3 snowLow = float3(0.98, 0.62, 0.58), snowHigh = float3(1.0, 0.66, 0.52), snowHalf = float3(0.56, 0.52, 0.78), snowShade = float3(0.34, 0.36, 0.64);
constant float3 rockLow = float3(0.83, 0.36, 0.30), rockHigh = float3(0.95, 0.40, 0.26), rockHalf = float3(0.46, 0.31, 0.50), rockShade = float3(0.23, 0.23, 0.45);
constant float3 ledgeUp = float3(0.56, 0.58, 0.82), ledgeSide = float3(0.34, 0.36, 0.62), ledgeSun = float3(0.16, 0.07, 0.02), shadeBase = float3(0.60, 0.56, 0.64);
constant float3 shadeSnow = float3(0.76, 0.72, 0.82), paintMax = float3(0.985, 0.92, 0.88), rimC = float3(0.50, 0.30, 0.32), pineDark = float3(0.10, 0.13, 0.20);
constant float3 pineMid = float3(0.18, 0.24, 0.28), pineTip = float3(0.26, 0.33, 0.32), stoneDark = float3(0.12, 0.11, 0.19), stoneLit = float3(0.27, 0.23, 0.33);
constant float3 dirtDark = float3(0.17, 0.14, 0.21), dirtLit = float3(0.30, 0.24, 0.30), farDim = float3(0.80, 0.76, 0.90), farLit = float3(1.42, 1.10, 0.95);
constant float glowK = 0.95, starsFrom = 0.95, streakK = 0.30, cloudHigh = 0.44, cloudK = 0.95, seaLevel = -150, fireK = 1.0;
constant float2 skySun = float2(0.80, 0.015);     // where the sky is brightest: azimuth, elevation
#elif SCENE == 3       // starlight
constant float3 zenith = float3(0.018, 0.055, 0.215), upperSky = float3(0.040, 0.120, 0.400), lowerSky = float3(0.420, 0.300, 0.560), horizonC = float3(0.980, 0.560, 0.340);
constant float3 sunGlow = float3(1.000, 0.780, 0.330), streakC = float3(0.70, 0.45, 0.62), cloudLit = float3(0.93, 0.52, 0.40), cloudWarm = float3(1.0, 0.68, 0.30);
constant float3 cloudMid = float3(0.45, 0.29, 0.42), cloudDark = float3(0.19, 0.17, 0.35), exposeLo = float3(0.82, 0.84, 0.94), exposeHi = float3(1.03, 0.98, 0.94);
constant float3 hazeC = float3(0.36, 0.24, 0.42), seaDark = float3(0.30, 0.24, 0.44), seaMid = float3(0.44, 0.32, 0.50), seaLit = float3(0.86, 0.52, 0.44);
constant float3 snowLow = float3(0.86, 0.50, 0.38), snowHigh = float3(0.90, 0.55, 0.40), snowHalf = float3(0.36, 0.26, 0.40), snowShade = float3(0.20, 0.17, 0.33);
constant float3 rockLow = float3(0.62, 0.32, 0.26), rockHigh = float3(0.70, 0.38, 0.28), rockHalf = float3(0.26, 0.18, 0.31), rockShade = float3(0.14, 0.12, 0.25);
constant float3 ledgeUp = float3(0.47, 0.56, 0.88), ledgeSide = float3(0.25, 0.33, 0.65), ledgeSun = float3(0.22, 0.13, 0.08), shadeBase = float3(0.46, 0.48, 0.62);
constant float3 shadeSnow = float3(0.72, 0.72, 0.86), paintMax = float3(0.985, 0.93, 0.90), rimC = float3(0.42, 0.26, 0.32), pineDark = float3(0.045, 0.075, 0.16);
constant float3 pineMid = float3(0.075, 0.12, 0.21), pineTip = float3(0.13, 0.18, 0.27), stoneDark = float3(0.13, 0.15, 0.30), stoneLit = float3(0.28, 0.31, 0.52);
constant float3 dirtDark = float3(0.18, 0.16, 0.27), dirtLit = float3(0.25, 0.22, 0.33), farDim = float3(0.62, 0.62, 0.76), farLit = float3(1.30, 0.95, 0.80);
constant float glowK = 1.0, starsFrom = 0.62, streakK = 0.12, cloudHigh = 0.33, cloudK = 0.96, seaLevel = -150, fireK = 1.0;
constant float2 skySun = float2(-0.10, 0.005);     // where the sky is brightest: azimuth, elevation
#elif SCENE == 4       // morning
constant float3 zenith = float3(0.330, 0.590, 0.920), upperSky = float3(0.480, 0.720, 0.965), lowerSky = float3(0.740, 0.860, 0.990), horizonC = float3(0.955, 0.950, 0.990);
constant float3 sunGlow = float3(1.000, 0.960, 0.900), streakC = float3(0.95, 0.97, 1.0), cloudLit = float3(1.0, 0.985, 0.99), cloudWarm = float3(1.0, 0.97, 0.95);
constant float3 cloudMid = float3(0.87, 0.89, 0.985), cloudDark = float3(0.73, 0.79, 0.965), exposeLo = float3(1.0, 1.0, 1.0), exposeHi = float3(1.0, 1.0, 1.0);
constant float3 hazeC = float3(0.62, 0.74, 0.97), seaDark = float3(0.66, 0.74, 0.97), seaMid = float3(0.82, 0.87, 0.99), seaLit = float3(0.99, 0.97, 0.98);
constant float3 snowLow = float3(0.935, 0.915, 0.965), snowHigh = float3(0.985, 0.925, 0.895), snowHalf = float3(0.66, 0.73, 0.965), snowShade = float3(0.47, 0.55, 0.90);
constant float3 rockLow = float3(0.72, 0.62, 0.76), rockHigh = float3(0.78, 0.64, 0.72), rockHalf = float3(0.50, 0.49, 0.78), rockShade = float3(0.36, 0.40, 0.73);
constant float3 ledgeUp = float3(0.84, 0.88, 1.00), ledgeSide = float3(0.58, 0.67, 0.97), ledgeSun = float3(0.10, 0.07, 0.02), shadeBase = float3(0.86, 0.88, 0.96);
constant float3 shadeSnow = float3(0.94, 0.95, 1.00), paintMax = float3(1.0, 0.985, 0.965), rimC = float3(0.30, 0.32, 0.45), pineDark = float3(0.10, 0.27, 0.44);
constant float3 pineMid = float3(0.17, 0.42, 0.52), pineTip = float3(0.33, 0.58, 0.62), stoneDark = float3(0.32, 0.35, 0.60), stoneLit = float3(0.58, 0.57, 0.78);
constant float3 dirtDark = float3(0.36, 0.32, 0.46), dirtLit = float3(0.46, 0.41, 0.54), farDim = float3(0.86, 0.92, 1.02), farLit = float3(1.45, 1.32, 1.22);
constant float glowK = 0.30, starsFrom = 2.0, streakK = 0.55, cloudHigh = 0.25, cloudK = 0.95, seaLevel = -150, fireK = 0.8;
constant float2 skySun = float2(0.95, 0.55);     // where the sky is brightest: azimuth, elevation
#endif

struct Uniforms {
    float4x4 viewProj;
    float4 camPos;    // w = time
    float4 camRight;  // w = tan(half fov x)
    float4 camUp;     // w = tan(half fov y)
    float4 camFwd;    // w = drawable height in pixels
    float4 sunDir;
    float4 firePos;   // xyz of the light, w = flickering intensity
    float4 wind;      // xyz, w = stoke amount 0...1
    float4 misc;      // y = how far the scene has turned into the ending, z = the ending's time
};

constexpr sampler rep(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler repFlat(filter::linear, mip_filter::linear, address::repeat);     // cheaper, for noise that needn't stay sharp at a shallow angle
constexpr sampler lin(filter::linear, address::clamp_to_edge);

static float ss(float a, float b, float x) { return smoothstep(a, b, x); }

// While quitting, everything driven by time is worked out for both the live scene and the ending, then blended.
struct Clock { float now, end, blend; };
static Clock clockOf(constant Uniforms& u) { return { u.camPos.w, u.misc.z, u.misc.y }; }

static float hash1(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// p is in noise cells; the texture tiles every 32
static float fbm(texture2d<float> t, float2 p, int oct, sampler how = rep) {
    float s = 0, a = 0.5, n = 0;
    for (int i = 0; i < oct; i++) {
        s += a * t.sample(how, p / 32.0)[i & 3];
        n += a; a *= 0.5;
        p = float2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + 5.3;
    }
    return s / n;
}

// rounded puffs: the painted cumulus shape
static float billow(texture2d<float> t, float2 p, int oct) {
    float s = 0, a = 0.5, n = 0;
    for (int i = 0; i < oct; i++) {
        float v = t.sample(rep, p / 32.0)[i & 3] * 2 - 1;
        s += a * (1 - sqrt(v * v + 0.004) * 1.9);
        n += a; a *= 0.48;
        p = float2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + 5.3;
    }
    return s / n;
}

// MARK: Sky

// Exposure for everything beyond the ledge: shadows sink, lit snow keeps its glow
static float3 dusk(float3 c) {
    float l = smoothstep(0.45, 0.95, dot(c, float3(0.45, 0.45, 0.10)));
    return c * mix(exposeLo, exposeHi, l);
}

static float3 skyGradient(float3 d, float3 sun) {
    float e = d.y;
    float3 c = mix(horizonC, lowerSky, ss(-0.02, 0.13, e));
    c = mix(c, upperSky, ss(0.09, 0.26, e));
    c = mix(c, zenith, ss(0.20, 0.50, e));
    // the glow sits low, on the left at dusk
#if SCENE == 0
    float2 h = normalize(d.xz), s = normalize(float2(sun.x, -0.75));
#else
    float2 h = normalize(d.xz), s = float2(sin(skySun.x), -cos(skySun.x));
#endif
    float az = saturate(dot(h, s));
    c = mix(c, sunGlow, pow(az, 5.0) * (1 - ss(-0.05, 0.24, e)) * glowK);
    return c;
}

struct FSOut { float4 pos [[position]]; float2 uv; };

vertex FSOut fullscreenVS(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    FSOut o; o.pos = float4(p * 2 - 1, 0, 1); o.uv = float2(p.x, 1 - p.y);
    return o;
}

#if SCENE == 1
// Thin wisps of cloud sweeping out from the sun, soft beams of light, and the sun itself
static float3 sunburst(float3 col, float az, float el, float time, texture2d<float> nt) {
    float2 q = float2(az - skySun.x, el - skySun.y);
    float r = length(q), a = atan2(q.x, q.y);           // the seam points down, behind the mountains
    float l = log(r + 0.12), bend = a + 0.35 * r, high = ss(0.05, 0.20, el);
    // soft beams, close to the sun
    float beam = 0.65 * fbm(nt, float2(a * 2.4 + 4.0, 1.5 + time * 0.004), 2) + 0.35 * fbm(nt, float2(a * 8.0 + 9.0, 7.0 - time * 0.005), 2);
    col = mix(col, float3(1.0, 0.76, 0.58), ss(0.40, 0.66, beam) * exp(-r * 2.6) * ss(0.03, 0.16, r) * 0.45);
    // a thin veil, and a few long wisps with dry, brushed edges
    float veil = fbm(nt, float2(bend * 1.7 + 2.0, l * 1.5 - time * 0.003), 4);
    float some = fbm(nt, float2(bend * 2.6 + 11.0, l * 1.9 - time * 0.004), 3) + 0.07 * ss(0.25, 0.70, q.x);
    float line = fbm(nt, float2(bend * 7.5 + 5.0, l * 0.70 - time * 0.003), 3), dry = fbm(nt, float2(bend * 34.0, l * 5.0 - time * 0.006), 3) - 0.5;
    col = mix(col, mix(cloudDark, cloudMid, 0.75), ss(0.46, 0.66, veil) * high * 0.40);
    float wisp = (1 - ss(0.010, 0.050, abs(line - 0.5) + dry * 0.05)) * ss(0.50, 0.62, some + dry * 0.12);
    col = mix(col, mix(cloudWarm, streakC, ss(0.15, 0.7, r)), wisp * high * ss(0.10, 0.28, r) * 0.85);
    // glow, star and disc
    col = min(col, 0.93);
    col = mix(col, float3(0.98, 0.56, 0.50), 0.55 * exp(-r * r * 26.0));                // rose further out, orange close by
    col = mix(col, float3(1.0, 0.68, 0.38), 0.85 * exp(-r * r * 170.0));
    col += float3(0.26, 0.11, 0.03) * exp(-r * 32.0);
    float star = 0.85 * exp(-abs(q.x) * 330.0 - abs(q.y) * 13.0) + 0.35 * exp(-abs(q.y) * 380.0 - abs(q.x) * 22.0);
    float2 w = float2(q.x + q.y, q.x - q.y) * 0.707;
    star += 0.25 * exp(-abs(w.x) * 400.0 - abs(w.y) * 26.0) + 0.45 * exp(-abs(w.y) * 400.0 - abs(w.x) * 13.0);
    col += float3(1.0, 0.72, 0.36) * star * (0.95 + 0.05 * sin(time * 0.7));
    return mix(col, float3(1.55, 1.36, 0.95), 1 - ss(0.013, 0.019, r));
}
#endif

#if SCENE == 3
static float3 starLayer(float2 at, float scale, float from, float big, float time) {
    float2 sp = at * scale, id = floor(sp);
    float r = hash1(id + scale);
    if (r < from) return 0;
    float2 c = 0.25 + 0.5 * float2(hash1(id + 7.1), hash1(id + 13.7)), q = fract(sp) - c;
    float size = big * (0.35 + 0.65 * pow(hash1(id + 3.3), 5.0)), tw = 0.7 + 0.3 * sin(time * (0.6 + 1.8 * hash1(id + 1.7)) + r * 90);
    return mix(float3(0.62, 0.80, 1.0), float3(1.0, 0.90, 0.82), hash1(id + 5.9)) * (1 - ss(size * 0.35, size, length(q))) * tw;
}

// The Milky Way, rising out of the afterglow
static float3 milkyWay(float3 col, float az, float el, float time, texture2d<float> nt) {
    if (el < 0.09) return col;                  // it only starts above this
    float x = az - skySun.x - 0.10 - 0.22 * el + 0.05 * sin(el * 9.0), wide = 0.10 + 0.30 * el;
    float2 p = float2(x * 9.0, el * 9.0);
    float n = fbm(nt, p + 1.7, 5), m = fbm(nt, p * 1.9 + 8.3, 5), rift = fbm(nt, float2(x * 11.0 + 4.0, el * 7.0 + 2.0), 5);
    float up = ss(0.10, 0.26, el), band = exp(-x * x / (wide * wide)) * up;
    float cloud = band * ss(0.28, 0.58, n) + 0.35 * exp(-x * x / (wide * wide * 5.0)) * up * ss(0.40, 0.70, m);
    float3 tint = mix(float3(0.66, 0.42, 0.78), float3(0.13, 0.42, 0.90), ss(0.18, 0.46, el));
    col = mix(col, tint, saturate(cloud * 1.05) * 0.82);
    col += float3(0.30, 0.52, 0.62) * band * ss(0.48, 0.76, n) * ss(0.40, 0.66, m) * 0.85;
    float dark = exp(-pow((x + 0.03 * sin(el * 14.0)) / (wide * 0.52), 2.0)) * up * ss(0.46, 0.58, rift);
    col = mix(col, float3(0.035, 0.055, 0.20), dark * 0.72);
    float shown = ss(0.10, 0.30, el);
    col += starLayer(float2(az, el), 210.0, 0.80 - 0.45 * band, 0.16, time) * 0.75 * shown;
    col += starLayer(float2(az, el), 60.0, 0.86, 0.075, time) * 1.25 * shown;
    return col;
}
#endif

static float3 skyColor(float3 d, float time, constant Uniforms& u, texture2d<float> nt) {
    float3 col = skyGradient(d, u.sunDir.xyz);
    float az = atan2(d.x, -d.z), el = d.y;
#if SCENE == 1
    col = sunburst(col, az, el, time, nt);
#elif SCENE == 3
    col += float3(1.0, 0.50, 0.12) * exp(-length(float2(az - skySun.x, (el - skySun.y) * 1.7)) * 6.0) * 0.75;
    col = milkyWay(col, az, el, time, nt);
#endif

    // stars
    float2 sp = float2(az, el) * 85.0, id = floor(sp);
    float r = hash1(id);
    if (r > starsFrom) {
        float2 c = 0.25 + 0.5 * float2(hash1(id + 7.1), hash1(id + 13.7));
        float dist = length(fract(sp) - c), size = 0.025 + 0.055 * pow(hash1(id + 3.3), 6.0);
        float tw = 0.65 + 0.35 * sin(time * (0.8 + 2.0 * hash1(id + 1.7)) + r * 90);
        col += float3(0.85, 0.92, 1.0) * (1 - ss(size * 0.4, size, dist)) * tw * ss(0.15, 0.34, el) * 0.9;
    }

    // high thin streaks
    if (streakK > 0 && el < 0.45) {
        float ci = fbm(nt, float2(az * 5.0 + el * 6.0 + time * 0.004, el * 34.0), 4);
        col = mix(col, streakC, ss(0.55, 0.74, ci) * streakK * ss(0.10, 0.2, el) * (1 - ss(0.30, 0.44, el)));
    }

    // cumulus banks, flat-shaded in three tones
    for (int layer = 0; layer < 2; layer++) {
        float k = float(layer);
        if (el > max(cloudHigh - 0.09 * k, 0.02) + 0.06) continue;      // no bank reaches this high
        float2 p = float2(az * (6.5 + 2.5 * k) + time * (0.0035 + 0.003 * k) + k * 9.0, el * (13.0 + 4.0 * k) + k * 4.0);
#if SCENE == 2
        p = float2(p.x * 0.62 + p.y * 0.42, p.y * 1.25 - p.x * 0.10);           // combed out by the wind
#endif
#if SCENE == 0
        float2 toSun = float2(-0.22, 0.20);
#else
        float2 toSun = normalize(float2(skySun.x - az, (skySun.y - el) * 2.0 + 0.001)) * 0.30;
#endif
        float b = billow(nt, p, 5), b2 = billow(nt, p + toSun, 4);
        float region = fbm(nt, float2(az * 2.1 + k * 11.0 + time * 0.002, 3.0 + k * 7.0), 2);
#if SCENE == 3
        region += 0.55 * (abs(az - skySun.x) - 0.34);       // the banks part around the Milky Way
#endif
        float top = mix(0.02, cloudHigh - 0.09 * k, ss(0.36, 0.66, region));
        float dens = b * 0.50 + 0.04 + (top - el) * 6.5;
        float a = ss(0.20, 0.27, dens) * ss(-0.10, 0.03, el);
#if SCENE == 1
        a *= ss(0.05, 0.20, length(float2(az, el) - skySun));       // none in front of the sun
#endif
        float light = (b - b2) * 1.05 + 0.40 + (el - top) * 2.6 + (region - 0.5) * 0.5;
#if SCENE == 0
        float3 lit = mix(cloudLit, cloudWarm, saturate(0.5 - az));
#else
        float3 lit = mix(cloudLit, cloudWarm, exp(-abs(az - skySun.x) * 1.6));
#endif
        float3 c = mix(cloudDark, cloudMid, ss(0.20, 0.27, light));
        c = mix(c, lit, ss(0.43, 0.52, light));
        c = mix(c, skyGradient(d, u.sunDir.xyz), 0.25 + 0.55 * (1 - ss(0.0, 0.16, el)));
        col = mix(col, c, a * (cloudK - 0.15 * k));
    }
    return col;
}

fragment float4 skyFS(FSOut in [[stage_in]], constant Uniforms& u [[buffer(0)]], texture2d<float> nt [[texture(0)]]) {
    float2 ndc = float2(in.uv.x * 2 - 1, 1 - in.uv.y * 2);
    float3 d = normalize(u.camFwd.xyz + u.camRight.xyz * ndc.x * u.camRight.w + u.camUp.xyz * ndc.y * u.camUp.w);
    Clock k = clockOf(u);
    float3 col = skyColor(d, k.now, u, nt);
    if (k.blend > 0) col = mix(col, skyColor(d, k.end, u, nt), k.blend);
    return float4(dusk(col), 1);
}

// Same shape as billow(), with an explicit mip level: automatic ones are wrong inside a ray march.
static float billowLod(texture2d<float> t, float2 p, int oct, float lod) {
    float s = 0, a = 0.5, n = 0;
    for (int i = 0; i < oct; i++) {
        float v = t.sample(rep, p / 32.0, level(lod + float(i)))[i & 3] * 2 - 1;
        s += a * (1 - sqrt(v * v + 0.004) * 1.9);
        n += a; a *= 0.48;
        p = float2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + 5.3;
    }
    return s / n;
}

// far puffs flatten into mist instead of shimmering
static float cloudCalm(float2 xz) { return 0.10 + 0.90 * exp(-length(xz) / 1500.0); }

static float cloudTopAt(texture2d<float> nt, float2 xz, float time, float base, float amp, int oct, float lod) {
    float2 q = xz / 430.0 + float2(time * 0.009, time * 0.003);
    float calm = cloudCalm(xz);
    float big = nt.sample(rep, q * 0.27 / 32.0, level(0)).w - 0.5;
    return base + clamp((billowLod(nt, q, oct, lod) - 0.42) * 1.35 + big * 1.5, -1.0, 1.0) * amp * calm;
}

static float cloudTop(texture2d<float> nt, float2 xz, Clock k, float base, float amp, int oct, float lod) {
    float h = cloudTopAt(nt, xz, k.now, base, amp, oct, lod);
    return k.blend > 0 ? mix(h, cloudTopAt(nt, xz, k.end, base, amp, oct, lod), k.blend) : h;
}

// MARK: Air: haze and the sea of clouds filling the valley

static float3 applyAir(float3 col, float3 P, constant Uniforms& u, texture2d<float> nt) {
    float3 cam = u.camPos.xyz;
    Clock time = clockOf(u);
    float3 v = P - cam;
    float dist = length(v);
    float3 dir = v / dist;

    float3 hz = skyGradient(normalize(float3(dir.x, 0.035, dir.z)), u.sunDir.xyz);
    float3 haze = mix(hazeC, hz, ss(2500, 9000, dist) * 0.75);
    float thin = 1 - 0.45 * ss(-100, 700, P.y);
    col = mix(col, haze, (1 - exp(-max(dist - 40, 0.0) / 6200.0)) * thin);

#if SCENE < 3
    // The cloud tops are a height field; marching it gives real overlapping puffs instead of a flat sheet.
    const float sea = seaLevel, amp = 95;
    if (dir.y < -0.004 && P.y < sea + amp) {
        float t0 = (sea + amp - cam.y) / dir.y, t1 = min(dist, (sea - amp - cam.y) / dir.y);
        const int steps = 36;
        float foot = 2 * u.camUp.w / u.camFwd.w / max(-dir.y, 0.02) / 27.0;   // pixel footprint in noise texels, per metre
        float dt = (t1 - t0) / float(steps), prev = 1, hit = -1;
        // Puffs only get flatter further out, so none can be higher than the tallest possible one where the ray enters.
        // Skip the steps above that, twice over because the new starting point is further out still.
        float skip = t0;
        for (int i = 0; i < 2; i++) skip = max(skip, (sea + amp * cloudCalm((cam + dir * skip).xz) - cam.y) / dir.y);
        for (int i = max(1, int((skip - t0) / dt) - 1); i <= steps; i++) {
            float t = t0 + dt * float(i);
            float3 q = cam + dir * t;
            float gap = q.y - cloudTop(nt, q.xz, time, sea, amp, 3, max(0.0, log2(t * foot)));
            if (gap < 0) { hit = t - dt * saturate(-gap / max(prev - gap, 1e-3)); break; }
            prev = gap;
        }
        if (hit > 0) {
            float3 q = cam + dir * hit;
            float lod = max(0.0, log2(hit * foot));
            float h = cloudTop(nt, q.xz, time, sea, amp, 5, lod);
            float hs = cloudTop(nt, q.xz + float2(-0.92, 0.38) * 75, time, sea, amp, 4, lod);
            float calm = exp(-hit / 1700.0), w = 0.05 + 0.16 * (1 - calm);
            float light = mix(0.50, 0.42 + (h - hs) / 88.0 + (h - sea) / 280.0, 0.25 + 0.75 * calm);
            float3 c = mix(seaDark, seaMid, ss(0.28 - w, 0.28 + w, light));
            c = mix(c, seaLit, ss(0.60 - w, 0.60 + w, light));
            c = mix(c, hz, ss(1500, 9000, hit) * 0.75);
            col = mix(col, c, ss(0, 60 + dist * 0.035, dist - hit));    // soft where it meets the slopes
        }
    }
#endif
    return col;
}

// MARK: Distant mountains

struct TV { float4 p; float4 n; };
struct TOut { float4 pos [[position]]; float3 wp; float3 n; float vis; float curv; };

vertex TOut terrainVS(uint id [[vertex_id]], const device TV* v [[buffer(1)]], constant Uniforms& u [[buffer(0)]]) {
    TOut o; float3 p = v[id].p.xyz;
    o.pos = u.viewProj * float4(p, 1); o.wp = p; o.n = v[id].n.xyz; o.vis = v[id].p.w; o.curv = v[id].n.w;
    return o;
}

fragment float4 terrainFS(TOut in [[stage_in]], constant Uniforms& u [[buffer(0)]], texture2d<float> nt [[texture(0)]]) {
    float3 N = normalize(in.n), P = in.wp;
    float dist = length(P - u.camPos.xyz);
    float farK = ss(500, 1600, dist);
    // brush texture: strokes run down the slope
    float2 uvA = float2(P.x + P.z * 0.6, P.y * 0.55) / mix(5.0, 46.0, farK);
    float strokes = fbm(nt, uvA, 4) - 0.5;
    float blot = fbm(nt, (P.xz + P.y * 0.4) / mix(14.0, 150.0, farK), 4) - 0.5;

    float snow = ss(0.50, 0.56, N.y + strokes * 0.55 + blot * 0.35 + (in.curv - 0.5) * 0.35 - 0.02);
    float ndl = dot(N, u.sunDir.xyz) + strokes * 0.16 + (in.curv - 0.5) * 0.4;
    float lit = ss(0.24, 0.30, ndl) * ss(0.30, 0.55, in.vis);
#if SCENE == 4
    lit *= 1 - 0.92 * ss(0.49, 0.53, fbm(nt, P.xz / float2(620, 900) + 2.0, 4)) * farK;      // the shadows of clouds
#endif
    float half_ = ss(0.02, 0.08, ndl + (in.curv - 0.5) * 0.3);

    float glow = ss(-100, 650, P.y);        // alpenglow warms the summits
    float3 snowLit = mix(snowLow, snowHigh, glow);
    float3 rockLit = mix(rockLow, rockHigh, glow);
    float3 s = mix(mix(snowShade, snowHalf, half_), snowLit, lit);
    float3 r = mix(mix(rockShade, rockHalf, half_), rockLit, lit);
    r *= 1 + strokes * 0.35;
    float3 col = mix(r, s, snow);
    if (farK < 1) col = mix(col * float3(0.80, 0.84, 0.92), col, farK);
#if SCENE == 4
    // beyond the planted trees the woods go on, painted on the lower slopes as specks that thin out on the way up
    float up = ss(-200, 10, P.y);
    if (dist > 850 && up < 1) {
        float stand = fbm(nt, P.xz / float2(560, 300) + 7.0, 3), speck = fbm(nt, float2(P.x / 6.0, P.z / 11 + P.y / 8), 2);
        float wood = ss(0.02, 0.10, stand - 0.47 - 0.16 * up) * ss(850, 1150, dist) * (1 - ss(0.6, 1.0, up));
        float tree = ss(0.60 - 0.26 * wood, 0.68 - 0.26 * wood, speck) * ss(0.0, 0.25, wood);       // single trees at the edges, closed further in
        col = mix(col, mix(float3(0.24, 0.44, 0.55), float3(0.36, 0.56, 0.68), lit), max(tree * 0.78, wood * 0.34));
    }
#endif
#if SCENE == 4
    float deep = length(in.n) - 2, soft = max(fwidth(deep), 0.002);
    if (deep > -soft) {        // the river: ice along its banks, then cold water with bright ripples
        float ripple = fbm(nt, float2(P.x / 120, P.z / 40), 4) - 0.5;
        float3 water = mix(float3(0.36, 0.60, 0.79), float3(0.22, 0.44, 0.66), ss(0.03, 0.18, deep + ripple * 0.2));
        water = mix(water, float3(0.66, 0.83, 0.96), ss(0.06, 0.11, ripple) * 0.75);
        water = mix(float3(0.80, 0.89, 0.985), water, ss(0.035, 0.050, deep + ripple * 0.10));
        col = mix(col, water * mix(0.88, 1.0, lit), ss(-soft, soft, deep));
    }
#endif
    return float4(dusk(applyAir(col, P, u, nt)), 1);
}

// MARK: Ledge and props

// How far the camp reaches. Beyond it things are seen through air, and only then does the forest begin.
#if SCENE == 0
constant float campEnd = 40;
#else
constant float campEnd = 62;
#endif

struct PV { float4 p; float4 n; float4 c; };
struct POut { float4 pos [[position]]; float3 wp; float3 n; float ao; float4 c; float mat [[flat]]; };

// how far a branch swings in x and bobs in y at time t
static float2 sway(float t, float ph, float y) {
    return float2(0.35 + 0.25 * sin(t * 0.7 + ph) + 0.12 * sin(t * 2.3 + ph * 1.7), sin(t * 1.9 + ph * 3 + y));
}

vertex POut propVS(uint id [[vertex_id]], const device PV* v [[buffer(1)]], constant Uniforms& u [[buffer(0)]]) {
    POut o; PV i = v[id]; float3 p = i.p.xyz;
    if (i.c.w > 0) {
        Clock k = clockOf(u);
        float ph = i.c.z + p.x * 0.35;
        float2 s = sway(k.now, ph, p.y);
        if (k.blend > 0) s = mix(s, sway(k.end, ph, p.y), k.blend);
        p.x += i.c.w * (u.wind.x * 0.55 + s.x * 0.8);
        p.z += i.c.w * u.wind.z * 0.4;
        p.y += i.c.x * i.c.w * 0.25 * s.y;
    }
    o.pos = u.viewProj * float4(p, 1); o.wp = p; o.n = i.n.xyz; o.ao = i.n.w; o.c = i.c; o.mat = i.p.w;
    return o;
}

// firelight, falling off in the hard rings of a cel painting
static float3 firelight(float3 P, float3 N, float soft, constant Uniforms& u, const device float4* occ, constant uint* sectors, float jitter) {
    float3 L = u.firePos.xyz - P; float d = length(L); L /= d;
    if (d > 16) return 0;
    float ndl = saturate(dot(N, L) * (1 - soft) + soft);
    float sh = 1;
    // only the objects that can stand between the fire and this direction; the same shadows as checking them all
    uint left = d < 9 ? sectors[uint((atan2(-L.z, -L.x) / M_PI_F + 1) * 32) & 63] : 0;
    while (left != 0 && sh > 0) {
        uint i = ctz(left); left &= left - 1;
        float3 c = occ[i].xyz - P; float R = occ[i].w;
        float along = dot(c, L);
        if (along <= 0 || along > d || dot(c, c) < R * R * 1.7) continue;
        float miss = sqrt(max(dot(c, c) - along * along, 0.0));
        sh = min(sh, ss(R * 0.80, R * (1.0 + 0.10 * along), miss));
    }
    float v = u.firePos.w * ndl * mix(0.12, 1.0, sh) / (1 + d * d * 0.17) + jitter * ss(9, 5, d);
    float3 c = float3(0.15, 0.055, 0.030) * ss(0.075, 0.095, v);
    c += float3(0.19, 0.085, 0.025) * ss(0.17, 0.20, v);
    c += float3(0.18, 0.115, 0.035) * ss(0.34, 0.38, v);
    c += float3(0.13, 0.115, 0.050) * ss(0.62, 0.68, v);
    return c + float3(0.20, 0.085, 0.025) * saturate(v);
}

static float logGlow(texture2d<float> nt, float4 c, float t) { return ss(0.50, 0.66, fbm(nt, float2(c.z * 9.0, c.y * 6.0) + t * 0.05, 3)); }
static float coalGlow(texture2d<float> nt, float2 xz, float t) { return ss(0.36, 0.60, fbm(nt, xz * 16.0 + float2(t * 0.11, -t * 0.07), 3)); }
static float glitter(float h, float3 V, float t) { return ss(0.90, 1.0, sin(h * 400 + t * 1.3 + dot(V.xz, float2(60, 47)))); }

#if BRUSHED
/// Separate brush strokes lying over each other, one for each cell of a grid. Each has its own place, angle, length, width
/// and shade, a clean start and a dry end.
struct Stroke { float2 mid, dir; float a, b, c, e, reach, wide; };

static Stroke strokeIn(float2 id, float grid, float seed, float2 fire) {
    Stroke s;
    s.a = hash1(id + seed); s.b = hash1(id + seed + 17.3); s.c = hash1(id + seed + 41.9); s.e = hash1(id + seed + 73.1);
    s.mid = (id + 0.5 + 0.7 * (float2(s.a, s.b) - 0.5)) * grid;
    s.reach = grid * mix(0.50, 0.98, s.b); s.wide = grid * mix(0.13, 0.36, s.c * s.c);
    // along the slope, swinging a little from place to place, and away from the fire close to it
    float2 off = s.mid - fire;
    float turn = 0.36 + 0.34 * sin(s.mid.x * 0.43 + s.mid.y * 0.29) + 0.22 * sin(s.mid.y * 0.71 - s.mid.x * 0.17 + 2.0) + (s.c - 0.5) * 0.9;
    float2 dir = float2(cos(turn), sin(turn)), out = off / max(length(off), 0.05);
    s.dir = normalize(mix(dir, dot(dir, out) < 0 ? -out : out, exp(-dot(off, off) / 9.0) * 0.9));
    if (s.e > 0.5) s.dir = -s.dir;                                  // pulled from either side
    return s;
}

// SceneData.fire: u.firePos flickers, and the strokes would twitch with it
constant float2 strokeFire = float2(-1.45, -0.55);
constant float strokeGrid[2] = { 1.05, 0.46 }, strokeSeed[2] = { 3.0, 57.0 }, strokeShift[2] = { 0.0, 0.7 };      // large and small ones

// Worked out once, because doing it for every pixel took a fifth of the drawing time: the strokes themselves, and which of
// the nine around a cell can touch each eighth of it. On average that is about one.
constant int strokeCells = 82;       // 80 across the map and one more on every side; the renderer knows it too

static int strokeAt(int2 cell, int k, constant int4& corner) {
    int2 i = cell - (k == 0 ? corner.xy : corner.zw) / 8 + 1;
    return (k * strokeCells + i.y) * strokeCells + i.x;
}

kernel void strokeList(device Stroke* list [[buffer(1)]], constant int4& corner [[buffer(0)]], uint3 at [[thread_position_in_grid]]) {
    int k = at.z; int2 cell = int2(at.xy) - 1 + (k == 0 ? corner.xy : corner.zw) / 8;
    list[strokeAt(cell, k, corner)] = strokeIn(float2(cell), strokeGrid[k], strokeSeed[k], strokeFire + strokeShift[k]);
}

kernel void strokeMap(texture2d_array<ushort, access::write> map [[texture(0)]], constant int4& corner [[buffer(0)]], uint3 at [[thread_position_in_grid]]) {
    int k = at.z; float grid = strokeGrid[k];
    float2 patch = float2(int2(at.xy) + (k == 0 ? corner.xy : corner.zw)), q = (patch + 0.5) / 8 * grid, home = floor(patch / 8);
    float slack = grid * 0.0925;                                    // half the diagonal of a patch, and a bit
    uint near = 0;
    for (int n = 0; n < 9; n++) {
        Stroke s = strokeIn(home + float2(n % 3 - 1, n / 3 - 1), grid, strokeSeed[k], strokeFire + strokeShift[k]);
        float2 d = q - s.mid;
        if (abs(dot(d, s.dir)) < 1.05 * s.reach + slack && abs(dot(d, float2(-s.dir.y, s.dir.x))) < 1.3 * s.wide + 0.056 * grid + slack) near |= 1 << n;
    }
    map.write(ushort4(near), at.xy, k);
}

/// x = the shade of the stroke on top (-0.5...0.5), y = the grain its bristles left.
static float2 brushStrokes(float2 q, int k, texture2d<float> nt, texture2d_array<ushort> map, const device Stroke* list, constant int4& corner) {
    float grid = strokeGrid[k];
    q += strokeShift[k];
    float2 cell = q / grid, home = floor(cell), sum = 0; float all = 1e-4;
    int2 patch = int2(floor(cell * 8)) - (k == 0 ? corner.xy : corner.zw);
    if (any(patch < 0) || any(patch >= int(map.get_width()))) return 0;
    uint near = map.read(uint2(patch), k).x;
    while (near != 0) {
        int n = ctz(near); near &= near - 1;
        Stroke s = list[strokeAt(int2(home) + int2(n % 3 - 1, n / 3 - 1), k, corner)];
        float2 d = q - s.mid;
        float x = dot(d, s.dir) / s.reach, y = (dot(d, float2(-s.dir.y, s.dir.x)) + 0.10 * grid * (s.e - 0.5) * x * x) / s.wide;
        if (abs(x) > 1.05 || abs(y) > 1.3) continue;
        float hair = nt.sample(rep, float2(x * 0.7 + s.a * 31.0, y * 3.4 + s.b * 27.0) / 32.0, level(0)).x - 0.5;
        float fine = nt.sample(rep, float2(x * 1.6 + s.c * 29.0, y * 9.0 + s.a * 23.0) / 32.0, level(0)).z - 0.5;
        float ink = ss(0.0, 0.22, 1 - abs(y) + hair * 0.45) * ss(0.0, 0.10, 1 - abs(x) + hair * (x > 0 ? 1.1 : 0.25));
        ink *= 1 - ss(0.15, 1.0, x) * ss(-0.10, 0.16, fine + hair * 0.5) * 0.9;      // the paint runs out
        float w = ink * exp(13.0 * s.e);                            // the stroke laid last covers the others
        sum += w * float2(s.a - 0.5, fine + hair * 0.6); all += w;
    }
    return sum / all;
}
#endif

fragment float4 propFS(POut in [[stage_in]], constant Uniforms& u [[buffer(0)]], const device float4* occ [[buffer(2)]], constant uint* sectors [[buffer(3)]],
#if BRUSHED
                       texture2d_array<ushort> strokes [[texture(1)]], const device Stroke* strokeList [[buffer(5)]], constant int4& corner [[buffer(4)]],
#endif
                       texture2d<float> nt [[texture(0)]]) {
    float3 P = in.wp, N = normalize(in.n), V = normalize(u.camPos.xyz - P);
    int m = int(in.mat + 0.5);
    float n1 = fbm(nt, (P.xz + P.y * 0.7) * 2.2, 4, repFlat) - 0.5;
    // on open snow the second noise would only shape the rock and dirt that it covers
    bool open = SCENE != 2 && m == 0 && N.y > 0.69 && in.c.x > 1.30;
    float n2 = open ? 0 : fbm(nt, float2(P.x + P.z, P.y * 0.6) * 7.0, 3, repFlat) - 0.5;
    Clock k = clockOf(u);

    float3 alb = 1, base; float snow = 0, soft = 0.25, glowing = 0, ao = in.ao, camD = length(P - u.camPos.xyz);
    float upN = N.y + n1 * 0.10;

    if (m == 0) {                                   // ledge
        float melt = 1 - ss(0.72, 0.86, in.c.x + n1 * 0.75);
        float cliff = 1 - ss(0.42, 0.52, N.y + n2 * 0.3);
        snow = (1 - melt) * (1 - cliff); soft = 0.30;
#if SCENE == 2
        snow *= ss(0.50, 0.54, fbm(nt, P.xz * float2(0.34, 0.62) + 4.0, 5, repFlat) - 0.10 * ss(1.5, 6.0, P.z));      // bare rock with snow in the hollows
#endif
        float3 dirt = mix(dirtDark, dirtLit, ss(0.48, 0.54, n2 + 0.5));
#if SCENE == 2
        dirt = mix(dirtDark, dirtLit, ss(0.47, 0.51, fbm(nt, P.xz * float2(0.9, 1.9), 4, repFlat)) * 0.8);
#endif
        base = mix(dirt, float3(0.27, 0.31, 0.50) * (1 + n2 * 0.6), cliff);
    } else if (m == 1) {                            // boulders
        float up = N.y * 0.5 + 0.5;
        base = mix(stoneDark, stoneLit, ss(0.35, 0.75, up + n2 * 0.25));
        base *= 0.92 + 0.16 * in.c.x + n2 * 0.25;
        snow = in.c.y * ss(0.44, 0.49, N.y + n1 * 0.7 + in.c.z * 0.18);
    } else if (m == 2) {                            // bark
        float grain = fbm(nt, float2(in.c.z * 14.0, in.c.y * 2.5 + in.c.z), 3, repFlat);
        base = mix(float3(0.20, 0.15, 0.22), float3(0.38, 0.29, 0.34), ss(0.44, 0.52, grain));
        base = mix(base, float3(0.085, 0.07, 0.10), in.c.x);
        snow = (1 - ss(0.1, 0.3, in.c.x)) * ss(0.58, 0.66, N.y + n1 * 0.5);
        if (in.c.x > 0.9) {
            glowing = logGlow(nt, in.c, k.now);
            if (k.blend > 0) glowing = mix(glowing, logGlow(nt, in.c, k.end), k.blend);
            glowing *= 1 - ss(0.35, 0.85, in.c.y);
        }
    } else if (m == 3) {                            // cut ends
        float ring = sin(in.c.y * 26.0 + n1 * 3);
        base = mix(float3(0.42, 0.33, 0.36), float3(0.56, 0.45, 0.44), ss(-0.1, 0.3, ring));
        base = mix(base, float3(0.10, 0.08, 0.11), in.c.x);
    } else if (m == 4) {                            // pine
        float2 around = normalize(N.xz + 1e-5);
        ao = 0.45 + 0.55 * in.c.x;
#if SCENE != 0
        bool below = dot(N, V) < -0.05 && camD <= campEnd;          // we look at the underside, where no snow lies
#endif
        if (dot(N, V) < 0) N = normalize(N + V * 1.2);
        float hem = in.c.x + n1 * 0.5;
        base = mix(pineDark, pineMid, ss(0.30, 0.42, hem));
        base = mix(base, pineTip, ss(0.72, 0.84, hem + n2 * 0.4));
        base *= 0.9 + 0.2 * fract(in.c.z * 7.13);
#if SCENE != 0
        base *= mix(float3(0.80, 0.96, 1.12), float3(1.26, 1.08, 0.86), fract(in.c.z * 3.71));     // some bluer, some more olive
#endif
        soft = 0.45;
        if (camD > campEnd) {
            snow = (1 - ss(0.70, 0.76, hem + n2 * 0.9)) * 0.95;
#if SCENE == 4
            snow = (1 - ss(0.46, 0.60, hem + n2 * 1.1 + n1 * 0.6)) * 0.80;      // less of it, or a whole wood turns into stripes
            base *= float3(0.92, 0.80, 0.74);
#endif
        } else {
            // snow lies on each branch: as much as it carries, lit on top, darker at the lip, with a shadow below
            float out = (in.c.x - in.c.y) / max(1 - in.c.y, 0.05);          // 0 where the branch appears, 1 at its tip
            // near the trunk the branches are one, so the top of the tree gets a cap
            float apart = in.c.y > 0 ? ss(0.10, 0.60, in.c.x) : ss(0.50, 0.90, in.c.x), middle = mix(0.6, in.ao, apart);
            float load = (fbm(nt, around * 3.0 + in.c.z * 3.0 + P.y * 0.6, 4, repFlat) - 0.5) * apart;
            float lip = 0.16 + 0.58 * middle + load * 1.3 + n2 * 0.35, depth = lip - out;
            snow = ss(-0.02, 0.02, depth);
            upN = 0.40 + 0.52 * ss(0.03, 0.42, depth + (middle - 0.5) * 0.16 + n1 * 0.22);
            base *= 1 - 0.45 * ss(-0.22, 0.0, depth);
        }
#if SCENE != 0
        if (below || in.ao < -1.5) { snow = 0; base *= 0.62; }
#endif
#if SCENE == 2
    } else if (m == 7) {                            // tent
        float fold = fbm(nt, float2(in.c.z * 7.0 + in.c.x * 1.5, in.c.y * 3.0), 3, repFlat) - 0.5, side = dot(N.xz, normalize(u.sunDir.xz));
        base = mix(float3(0.33, 0.29, 0.36), float3(0.58, 0.50, 0.48), ss(0.05, 0.20, side + fold * 0.5));
        base = mix(base, float3(0.86, 0.66, 0.54), ss(0.55, 0.70, side + fold * 0.5));
        base *= 1 - 0.28 * ss(0.955, 0.985, in.c.x) - 0.25 * (1 - ss(0.0, 0.05, in.c.y));
        base *= 1.35; soft = 0.35;
    } else if (m == 9) {                            // the mouth of the cave: brush strokes along the arch
        float a = fbm(nt, float2(in.c.y * 46.0, in.c.x * 15.0 + in.c.y * 9.0), 4, repFlat), b = fbm(nt, float2(in.c.y * 120.0 + 5.0, in.c.x * 34.0 - in.c.y * 20.0), 3, repFlat);
        float tone = a * 0.75 + b * 0.35 + (N.z - 0.45) * 0.22 + N.y * 0.10;
        base = mix(float3(0.050, 0.040, 0.075), float3(0.105, 0.095, 0.165), ss(0.50, 0.54, tone));
        base = mix(base, float3(0.170, 0.170, 0.270), ss(0.62, 0.66, tone));
        base = mix(base, float3(0.36, 0.22, 0.26), (1 - ss(0.0, 0.004, in.c.x)) * 0.6);       // the light outside catches the edge
        base *= 1.5; soft = 0.35;
#endif
#if SCENE == 2 || SCENE == 3
    } else if (m == 6) {                            // bulbs and lit windows
        return float4(in.c.rgb, 1);
    } else if (m == 8) {                            // cabin boards, and the snow on its roof
        float line = fract(in.c.y * 5.6), grain = fbm(nt, float2(in.c.z * 1.6, in.c.y * 13.0), 3, repFlat);
        base = mix(float3(0.23, 0.13, 0.17), float3(0.36, 0.20, 0.20), ss(0.46, 0.54, grain));
        base *= 1 - 0.5 * (1 - ss(0.04, 0.12, min(line, 1 - line)));
        base *= in.c.x < 0 ? 0.80 : 1.45; snow = max(in.c.x, 0.0);
#endif
    } else {                                        // coals
        base = float3(0.10, 0.06, 0.08); glowing = coalGlow(nt, P.xz, k.now);
        if (k.blend > 0) glowing = mix(glowing, coalGlow(nt, P.xz, k.end), k.blend);
    }

#if SCENE == 2
    if (m != 9) snow *= 1 - ss(2.0, 6.0, P.z + n1 * 5);         // none gets this far into the cave
#endif
    float2 brush = 0;                               // the shade and the grain of the strokes; faint, or they look like stains
#if BRUSHED
    if (m == 0 && camD < 30 && snow > 0.01) {
        float2 q = P.xz + float2(0, P.y * 0.5);
        float2 large = brushStrokes(q, 0, nt, strokes, strokeList, corner), small = camD < 18 ? brushStrokes(q, 1, nt, strokes, strokeList, corner) * (1 - ss(12, 18, camD)) : 0;
        brush = float2(large.x * 0.62 + small.x * 0.48, large.y * 0.58 + small.y * 0.42) * (1 - ss(16, 30, camD));
    }
#endif
    float3 snowCol = mix(ledgeSide, ledgeUp, ss(0.80, 0.93, upN) * 0.65 + ss(0.45, 0.70, upN) * 0.35);
#if BRUSHED
    snowCol *= 1 + brush.x * 0.15 + brush.y * 0.07;
#endif
    snowCol += ledgeSun * ss(0.12, 0.24, N.x * u.sunDir.x + N.z * u.sunDir.z + n1 * 0.06);
    float3 amb = mix(base, snowCol, snow);
    alb = mix(base * 1.9 + 0.08, float3(0.90, 1.08, 1.45), snow);
    amb *= mix(float3(0.50, 0.55, 0.78), float3(1), ao);

    if (camD < campEnd) {
        amb *= mix(shadeBase, shadeSnow, snow);            // the ledge is in evening shade, so the fire owns it
#if SCENE == 2
        if (m != 9) amb *= mix(float3(1), float3(0.36, 0.34, 0.44), ss(1.0, 8.5, P.z + n1 * 3));     // darker towards us
#endif
        float3 fl = firelight(P, N, soft, u, occ, sectors, n1 * 0.05 + brush.x * 0.030 + brush.y * 0.012) * mix(0.55, 1.0, ao);
        fl *= fireK;
#if SCENE == 2
        if (m == 0 || m == 9) {           // the lantern, in the same hard rings as the fire
            float v = in.c.z + n1 * 0.05;
            fl += float3(0.10, 0.045, 0.020) * ss(0.06, 0.08, v) + float3(0.17, 0.085, 0.030) * ss(0.17, 0.20, v) + float3(0.24, 0.14, 0.05) * ss(0.40, 0.45, v) + float3(0.14, 0.07, 0.025) * saturate(v);
        }
#endif
        amb = amb * (1 - saturate(fl.r * mix(float3(0.2, 0.45, 0.85), float3(0.12, 0.28, 0.62), snow))) + alb * fl * 1.05;
        amb = min(amb, paintMax);   // painted surfaces never glow; only flame does
#if SCENE == 1 || SCENE == 4
        float sunlit = saturate(in.c.y + (brush.x * 1.36 + brush.y * 0.64) * in.c.y * (1 - in.c.y));      // on the ground; the strokes roughen the edges of the shadows
#endif
#if SCENE == 1
        // the first light, between the shadows that reach towards us
        if (m == 0) amb = mix(amb, min(amb * float3(1.42, 1.12, 0.94) + float3(0.10, 0.03, 0.0), paintMax), sunlit * snow * ss(0.02, 0.09, dot(N, u.sunDir.xyz) + n1 * 0.05) * 0.85);
#endif
#if SCENE == 4
        // sunlight between the long shadows of the trees
        float sunny = m == 0 ? sunlit * ss(0.10, 0.22, dot(N, u.sunDir.xyz) + n1 * 0.10) : ss(0.10, 0.20, dot(N, u.sunDir.xyz) + n1 * 0.3);
        if (m == 0) amb *= mix(float3(0.68, 0.76, 0.94), float3(0.97), sunny);
        amb = mix(amb, min(amb * float3(1.20, 1.09, 0.96) + float3(0.03, 0.01, 0.0), float3(0.985, 0.945, 0.905)), sunny * (m == 4 ? 0.6 : 1.0));
#endif
        // cool rim against the bright valley
        float rim = pow(1 - saturate(dot(N, V)), 3.0) * saturate(-N.z * 0.7 + 0.5);
        amb += rimC * ss(0.30, 0.42, rim) * (m == 0 || m == 9 ? 0.0 : m == 4 ? 0.55 - 0.35 * snow : 0.55);
        // snow glitter
        if (snow > 0.5) {
            float2 g = P.xz * 42.0, gi = floor(g);
            float h = hash1(gi), blink = glitter(h, V, k.now);
            if (k.blend > 0) blink = mix(blink, glitter(h, V, k.end), k.blend);
            amb += blink * step(0.93, h) * (1 - ss(0.10, 0.22, length(fract(g) - 0.5))) * 0.55 * (1 - ss(4, 11, camD));
        }
    } else {
        float lit = ss(0.18, 0.30, dot(N, u.sunDir.xyz));
        amb *= mix(farDim, farLit, lit);
    }
    float heat = 0.75 + 0.25 * u.firePos.w + 0.5 * u.wind.w;
    amb = mix(amb, mix(float3(1.0, 0.24, 0.08), float3(1.5, 0.85, 0.32), glowing) * heat, glowing);
    return float4(camD > campEnd ? dusk(applyAir(amb, P, u, nt)) : amb, 1);
}

// MARK: Flame

struct QOut { float4 pos [[position]]; float2 uv; };

vertex QOut flameVS(uint id [[vertex_id]], constant Uniforms& u [[buffer(0)]], constant float3& base [[buffer(1)]]) {
    float2 c = float2(id & 1, id >> 1);
    float3 toCam = u.camPos.xyz - base; toCam.y = 0; toCam = normalize(toCam);
    float3 right = normalize(cross(float3(0, 1, 0), toCam));
    float size = 1.0 + 0.45 * u.wind.w;
    float3 p = base + right * (c.x * 2 - 1) * 0.68 * size + float3(0, c.y * 1.12 * size - 0.08, 0) + toCam * 0.10;
    QOut o; o.pos = u.viewProj * float4(p, 1); o.uv = float2(c.x * 2 - 1, c.y);
    return o;
}

static float flameField(texture2d<float> nt, float2 uv, float t, float lean, float seed) {
    float y = uv.y;
    float x = uv.x - lean * y * y;
    float sway = nt.sample(rep, float2(seed, y * 1.7 - t * 1.25) / 32.0 + 0.13 * seed).x - 0.5;
    float curl = nt.sample(rep, float2(x * 3.2 + seed * 3.0, y * 4.2 - t * 2.6) / 32.0).y - 0.5;
    x += (sway * 0.85 + curl * 0.50) * y;
    float w = 0.62 * pow(saturate(y + 0.05), 0.36) * pow(saturate(1 - y), 0.80);
    float body = 1 - abs(x) / max(w, 1e-3);
    float lick = nt.sample(rep, float2(x * 5.5 + seed, y * 3.4 - t * 3.1) / 32.0).z;
    return body - (lick - 0.34) * 2.6 * ss(0.12, 0.85, y);
}

// the back, middle and core layers of the flame at time t
static float3 flameLayers(texture2d<float> nt, float2 uv, float t, float lean) {
    return float3(flameField(nt, float2(uv.x * 0.92, uv.y), t * 0.9, lean, 4.7),
                  flameField(nt, float2(uv.x * 1.22 + 0.05, uv.y * 1.22), t, lean, 1.3),
                  flameField(nt, float2(uv.x * 1.75 - 0.03, uv.y * 1.75), t * 1.1, lean, 8.1));
}

fragment float4 flameFS(QOut in [[stage_in]], constant Uniforms& u [[buffer(0)]], texture2d<float> nt [[texture(0)]]) {
    Clock k = clockOf(u);
    float lean = clamp(u.wind.x * 0.30, -0.9, 0.9);
    float2 uv = in.uv;
    float3 f = flameLayers(nt, uv, k.now, lean);
    if (k.blend > 0) f = mix(f, flameLayers(nt, uv, k.end, lean), k.blend);
    float back = f.x, mid = f.y, core = f.z;
    float e = 0.045;
    float4 c = float4(0);
    c = mix(c, float4(0.96, 0.26, 0.13, 0.86), ss(0, e, back));
    c = mix(c, float4(1.02, 0.46, 0.13, 1), ss(0.24, 0.24 + e, back));
    c = mix(c, float4(1.10, 0.70, 0.20, 1), ss(0.02, 0.02 + e, mid));
    c = mix(c, float4(1.20, 0.94, 0.42, 1), ss(0.05, 0.05 + e, core));
    c = mix(c, float4(1.35, 1.24, 0.84, 1), ss(0.44, 0.44 + e, core));
    float cut = ss(0.0, 0.05, uv.y) * (1 - ss(0.93, 1.0, abs(uv.x)));
    c.a *= cut;
    return float4(c.rgb * c.a, c.a);
}

// MARK: Snow and embers (premultiplied; a negative c.a marks an ember)

struct Particle { float4 p; float4 c; float4 smear; };   // p.w = radius, |c.a| = opacity, smear = travel while the shutter is open
struct PtOut { float4 pos [[position]]; float2 uv; float4 c [[flat]]; float ember [[flat]]; float smear [[flat]]; };

vertex PtOut particleVS(uint vid [[vertex_id]], uint iid [[instance_id]], const device Particle* ps [[buffer(1)]],
                        constant Uniforms& u [[buffer(0)]]) {
    Particle q = ps[iid];
    float2 c = float2(vid & 1, vid >> 1) * 2 - 1;
    float depth = max(dot(q.p.xyz - u.camPos.xyz, u.camFwd.xyz), 0.05);
    float pix = depth * u.camUp.w * 2 / u.camFwd.w;            // world size of one pixel here
    float r = max(q.p.w, pix * 1.1);
    float fade = min(1.0, q.p.w * q.p.w / (r * r) * 1.6 + 0.25);
    float2 travel = float2(dot(q.smear.xyz, u.camRight.xyz), dot(q.smear.xyz, u.camUp.xyz));
    float len = length(travel), s = len * 0.5 / r;             // half the streak, in radii
    float2 along = len > 1e-6 ? travel / len : float2(1, 0);
    c.x *= 1 + s;
    float2 off = along * c.x + float2(-along.y, along.x) * c.y;
    float3 p = q.p.xyz + (u.camRight.xyz * off.x + u.camUp.xyz * off.y) * r;
    PtOut o; o.pos = u.viewProj * float4(p, 1); o.uv = c; o.smear = s; o.ember = q.c.a < 0 ? 1 : 0;
    float a = abs(q.c.a) * fade * ss(0.35, 1.1, depth) / (1 + s);
    float3 col = q.c.rgb;
    if (o.ember < 0.5) {
        float d = length(q.p.xyz - u.firePos.xyz);
        col = mix(col, float3(1.15, 0.68, 0.36), saturate(u.firePos.w * 1.5 / (1 + d * d * 0.7)));
    }
    o.c = float4(col, a);
    return o;
}

fragment float4 particleFS(PtOut in [[stage_in]]) {
    float r = length(float2(max(abs(in.uv.x) - in.smear, 0.0), in.uv.y));
    float a = (in.ember > 0.5 ? 1 - ss(0.35, 1.0, r) : 1 - ss(0.45, 1.0, r)) * in.c.a;
    return float4(in.c.rgb * a, in.ember > 0.5 ? a * 0.85 : a);
}

// MARK: Post

fragment float4 brightFS(FSOut in [[stage_in]], texture2d<float> src [[texture(0)]]) {
    float2 px = 1.0 / float2(src.get_width(), src.get_height());
    float3 c = 0;
    for (int i = 0; i < 4; i++) c += min(src.sample(lin, in.uv + px * (float2(i & 1, i >> 1) * 2 - 1)).rgb, 4.0);
    c *= 0.25;
    // warm highlights bloom; pale snow and sky mostly do not
    float lum = max(c.r, max(c.g, c.b)), warm = saturate((c.r - c.b) * 1.6);
    return float4(c * max(ss(1.0, 1.5, lum), ss(0.94, 1.12, lum) * warm * 0.8), 1);
}

fragment float4 downFS(FSOut in [[stage_in]], texture2d<float> src [[texture(0)]]) {
    float2 h = 0.5 / float2(src.get_width(), src.get_height()) * 2;
    float3 c = src.sample(lin, in.uv).rgb * 4;
    c += src.sample(lin, in.uv - h).rgb + src.sample(lin, in.uv + h).rgb;
    c += src.sample(lin, in.uv + float2(h.x, -h.y)).rgb + src.sample(lin, in.uv - float2(h.x, -h.y)).rgb;
    return float4(c / 8, 1);
}

fragment float4 upFS(FSOut in [[stage_in]], texture2d<float> src [[texture(0)]]) {
    float2 h = 0.5 / float2(src.get_width(), src.get_height());
    float3 c = 0;
    c += src.sample(lin, in.uv + float2(-h.x * 2, 0)).rgb + src.sample(lin, in.uv + float2(h.x * 2, 0)).rgb;
    c += src.sample(lin, in.uv + float2(0, -h.y * 2)).rgb + src.sample(lin, in.uv + float2(0, h.y * 2)).rgb;
    c += 2 * (src.sample(lin, in.uv + h).rgb + src.sample(lin, in.uv - h).rgb);
    c += 2 * (src.sample(lin, in.uv + float2(h.x, -h.y)).rgb + src.sample(lin, in.uv + float2(-h.x, h.y)).rgb);
    return float4(c / 12, 1);
}

fragment float4 compositeFS(FSOut in [[stage_in]], texture2d<float> scene [[texture(0)]], texture2d<float> bloom [[texture(1)]]) {
    float3 c = scene.sample(lin, in.uv).rgb + bloom.sample(lin, in.uv).rgb * 0.30;
    float2 q = in.uv - 0.5;
    c *= 1 - 0.30 * ss(0.32, 0.85, length(q * float2(1.0, 0.95)));
    float lum = dot(c, float3(0.3, 0.55, 0.15));
    c = mix(float3(lum), c, 1.10);
    c = select(c, 0.82 + 0.18 * (1 - exp(-(c - 0.82) / 0.18)), c > 0.82);    // soft shoulder
    c += (hash1(in.pos.xy) - 0.5) / 255.0;                                    // hides gradient banding
    return float4(saturate(c), 1);
}

// Crossfade used to close the recorded loop
fragment float4 mixFS(FSOut in [[stage_in]], texture2d<float> a [[texture(0)]], texture2d<float> b [[texture(1)]], constant float& k [[buffer(0)]]) {
    return float4(mix(a.sample(lin, in.uv).rgb, b.sample(lin, in.uv).rgb, k), 1);
}
