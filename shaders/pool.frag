#version 460 core
// A sunlit pool seen from its edge. The bright web on the tiles is not a
// texture: it is the light the waves above focus there, found from how much
// the refracted rays converge (the determinant of their Jacobian).
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uNight;
// x, y in pixels, age in seconds, strength.
uniform vec4 uDrop0;
uniform vec4 uDrop1;
uniform vec4 uDrop2;
uniform vec4 uDrop3;

out vec4 fragColor;

// Slope (xy) and curvature (xx, yy, xy) of the surface.
vec2 slope;
vec3 curve;

void wave(vec2 q, vec2 k, float speed, float amp) {
  float ph = dot(q, k) + uTime * speed;
  slope += amp * k * cos(ph);
  curve -= amp * vec3(k.x * k.x, k.y * k.y, k.x * k.y) * sin(ph);
}

void surface(vec2 q) {
  slope = vec2(0.0);
  curve = vec3(0.0);
  // Bends the long crests so the pattern never looks like a grid.
  q += 0.10 * vec2(sin(q.y * 2.3 + uTime * 0.5), sin(q.x * 2.7 - uTime * 0.4));
  wave(q, vec2(1.9, 2.3), 0.9, 0.0180);
  wave(q, vec2(-3.4, 1.6), 1.1, 0.0120);
  wave(q, vec2(5.6, 2.9), -1.4, 0.0100);
  wave(q, vec2(-3.7, 5.9), 1.5, 0.0100);
  wave(q, vec2(7.9, -4.1), 1.7, 0.0078);
  wave(q, vec2(-8.3, -5.2), -1.9, 0.0066);
  wave(q, vec2(2.2, 11.1), 2.1, 0.0050);
  wave(q, vec2(-12.6, 3.3), 2.4, 0.0032);
  wave(q, vec2(10.4, 12.2), 2.8, 0.0016);
}

// Where a pixel meets the water. Nearer the top of the picture is farther off.
float depthAt(vec2 px) {
  return 1.0 / (0.62 + 0.75 * px.y / uSize.y);
}

vec2 toWater(vec2 px) {
  float depth = depthAt(px);
  // The second part follows the height, so tiles stay square in any shape.
  return vec2((px.x - 0.5 * uSize.x) / 150.0, -uSize.y / 84.0) * depth;
}

vec2 ripple(vec2 q, vec4 drop) {
  if (drop.w <= 0.0) return vec2(0.0);
  vec2 away = q - toWater(drop.xy);
  float d = length(away) + 1e-4;
  float front = d - drop.z * 0.75;
  float ring = exp(-60.0 * front * front) * exp(-1.5 * drop.z);
  return away / d * ring * cos(front * 34.0) * 0.55 * drop.w;
}

vec3 sky(vec3 r) {
  vec3 day = mix(vec3(0.86, 0.95, 0.97), vec3(0.28, 0.58, 0.80), clamp(r.y, 0.0, 1.0));
  vec3 night = mix(vec3(0.10, 0.17, 0.22), vec3(0.02, 0.05, 0.10), clamp(r.y, 0.0, 1.0));
  return mix(day, night, uNight);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 q = toWater(px);
  float dist = 1.9 * depthAt(px);

  surface(q);
  vec2 g = slope + ripple(q, uDrop0) + ripple(q, uDrop1) + ripple(q, uDrop2) + ripple(q, uDrop3);
  vec3 n = normalize(vec3(-g.x, 1.0, -g.y));

  vec3 eye = normalize(vec3(q.x * 0.35, -1.25, -dist * 0.55));
  vec3 into = refract(eye, n, 0.752);
  float path = 0.62 / max(-into.y, 0.2);
  vec2 bed = q + into.xz * path;

  // Light reaching the floor, split slightly by colour as real water does.
  surface(bed);
  vec3 focus = vec3(0.95, 1.0, 1.05) * 0.62;
  vec3 a = 1.0 + focus * curve.x;
  vec3 b = 1.0 + focus * curve.y;
  vec3 det = a * b - focus * focus * curve.z * curve.z;
  vec3 caustic = min(0.30 / (abs(det) + 0.09), vec3(3.0));

  // Mosaic floor.
  vec2 grid = bed / 0.15;
  vec2 cell = floor(grid);
  vec2 f = abs(fract(grid) - 0.5);
  float line = smoothstep(0.42, 0.42 + 0.03 * dist, max(f.x, f.y));
  float speck = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
  vec3 tile = mix(vec3(0.30, 0.66, 0.96), vec3(0.62, 0.86, 1.00), speck);
  tile = mix(tile, vec3(0.90, 0.95, 1.00), line * 0.85 / max(dist, 1.0));

  vec3 sun = mix(vec3(1.0, 0.97, 0.88), vec3(0.34, 0.46, 0.66), uNight);
  vec3 lit = tile * (0.50 + 1.35 * caustic) * sun;
  vec3 absorbed = exp(-vec3(1.30, 0.42, 0.06) * path * (0.7 + 0.16 * dist));
  vec3 col = lit * absorbed + mix(vec3(0.0, 0.05, 0.14), vec3(0.0, 0.01, 0.06), uNight);

  // Sky on the surface, stronger at a glancing angle, and the sun's glints.
  vec3 r = reflect(eye, n);
  float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(-eye, n), 0.0, 1.0), 5.0);
  col = mix(col, sky(r), clamp(fresnel * 1.15, 0.0, 1.0));
  // The sun is a small, very bright disc, so its glints are hard-edged.
  float glint = smoothstep(0.9988, 0.9998, dot(r, normalize(vec3(0.30, 0.74, -0.62))));
  col += glint * mix(vec3(3.5, 3.4, 3.1), vec3(0.35, 0.5, 0.55), uNight);

  col = 1.0 - exp(-col * 1.25);
  // Silver, with the range the blue had.
  float grey = smoothstep(0.08, 0.92, dot(col, vec3(0.30, 0.50, 0.20)));
  fragColor = vec4(vec3(clamp(grey, 0.0, 1.0)), 1.0);
}
