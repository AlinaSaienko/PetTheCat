#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Moves a painted tail like a real one: a slow bend that starts at the base and travels out to the tip,
// so the tip follows a moment later and curls a little more than the rest.
// Each spot turns around the hinge by an angle that depends on how far along the tail it is (the weight
// grid: 0 where the tail touches the body, 1 at the tip), so the tail stays joined to the body.
// Returns where to read the still picture for this pixel.
[[ stitchable ]] float2 tailBend(float2 pos, float2 hinge, float amp, float phase, float2 origin, float cell, float cells,
                                 device const float *w, int count) {
    int n = int(cells);
    float2 g = clamp((pos - origin) / cell - 0.5, float2(0), float2(cells - 1));
    int x0 = int(floor(g.x)), y0 = int(floor(g.y));
    int x1 = min(x0 + 1, n - 1), y1 = min(y0 + 1, n - 1);
    float fx = g.x - float(x0), fy = g.y - float(y0);
    float top = mix(w[y0 * n + x0], w[y0 * n + x1], fx);
    float bottom = mix(w[y1 * n + x0], w[y1 * n + x1], fx);
    float s0 = mix(top, bottom, fy);
    // the whole tail leans a little with the beat, and a wave runs down it towards the tip
    float t = -amp * (0.40 * s0 * sin(phase) + 0.60 * s0 * s0 * sin(phase - 1.9 * s0));
    float2 d = pos - hinge;
    float s = sin(t), c = cos(t);
    return hinge + float2(d.x * c - d.y * s, d.x * s + d.y * c);
}
