#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Bends a painted tail around its hinge. Each spot turns by `angle` times its weight from the grid
// (0 where the tail touches the body, 1 well away from it), so the tail stays joined to the body.
// Returns where to read the unbent picture for this pixel.
[[ stitchable ]] float2 tailBend(float2 pos, float2 hinge, float angle, float2 origin, float cell, float cells,
                                 device const float *w, int count) {
    int n = int(cells);
    float2 g = clamp((pos - origin) / cell - 0.5, float2(0), float2(cells - 1));
    int x0 = int(floor(g.x)), y0 = int(floor(g.y));
    int x1 = min(x0 + 1, n - 1), y1 = min(y0 + 1, n - 1);
    float fx = g.x - float(x0), fy = g.y - float(y0);
    float top = mix(w[y0 * n + x0], w[y0 * n + x1], fx);
    float bottom = mix(w[y1 * n + x0], w[y1 * n + x1], fx);
    float t = -angle * mix(top, bottom, fy);
    float2 d = pos - hinge;
    float s = sin(t), c = cos(t);
    return hinge + float2(d.x * c - d.y * s, d.x * s + d.y * c);
}
