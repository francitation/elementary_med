#version 460 core
// Ambient light for the app canvas: soft pools, a faint shaft from the
// top-left light, a vignette and dither so the dark gradient never bands.
// Painted once per size and cached; nothing here animates.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uWarm;

out vec4 fragColor;

vec3 rgb(float r, float g, float b) { return vec3(r, g, b) / 255.0; }

float pool(vec2 p, vec2 c, float r) {
  float d = clamp(length(p - c) / r, 0.0, 1.0);
  // Smooth, wide shoulder: reads as diffuse light, not a disc.
  float f = 1.0 - smoothstep(0.0, 1.0, d);
  return f * f;
}

float hash(vec2 p) {
  p = fract(p * vec2(443.897, 441.423));
  p += dot(p, p.yx + 19.19);
  return fract((p.x + p.y) * p.x);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 uv = px / uSize;
  float w = uSize.x, h = uSize.y;
  float s = max(w, 320.0);

  vec3 top = rgb(7.0, 19.0, 48.0);
  vec3 mid = rgb(4.0, 10.0, 25.0);
  vec3 bottom = rgb(10.0, 7.0, 24.0);
  vec3 col = uv.y < 0.45
      ? mix(top, mid, smoothstep(0.0, 0.45, uv.y))
      : mix(mid, bottom, smoothstep(0.45, 1.0, uv.y));

  vec3 blue = rgb(62.0, 139.0, 255.0);
  vec3 violet = rgb(124.0, 92.0, 255.0);
  vec3 salmon = rgb(255.0, 156.0, 134.0);
  vec3 amber = rgb(255.0, 211.0, 90.0);

  col += blue * 0.17 * pool(px, vec2(w * 0.1, -h * 0.02), s * 0.9);
  col += violet * mix(0.13, 0.06, uWarm) * pool(px, vec2(-w * 0.1, h * 0.78), s * 0.85);
  col += salmon * mix(0.055, 0.14, uWarm) * pool(px, vec2(w * 1.05, h * 0.52), s * 0.75);
  col += amber * 0.07 * uWarm * pool(px, vec2(w * 0.2, h * 1.02), s * 0.7);

  // A faint shaft falling from the top-left light, fading with depth.
  vec2 dir = normalize(vec2(0.55, 1.0));
  vec2 rel = px - vec2(w * 0.05, -h * 0.05);
  float across = abs(rel.x * dir.y - rel.y * dir.x) / s;
  float along = clamp(dot(rel, dir) / (h * 0.9), 0.0, 1.0);
  float shaft = exp(-across * across * 10.0) * (1.0 - along) * (1.0 - along);
  col += rgb(175.0, 207.0, 255.0) * 0.06 * shaft;

  // Gentle vignette keeps the edges from glowing.
  vec2 v = uv - vec2(0.5, 0.45);
  col *= 1.0 - 0.22 * dot(v, v) * 1.6;

  // Dither: ±1.5/255 of blue noise-ish grain breaks 8-bit banding.
  col += (hash(px) - 0.5) * (3.0 / 255.0);

  fragColor = vec4(col, 1.0);
}
