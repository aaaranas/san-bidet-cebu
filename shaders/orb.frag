#version 460 core
// A glass ball part filled with water. The ray through each pixel is followed
// into the ball, onto the water and out of the far side.
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uLevel;
// Lean of the water, sideways and away.
uniform vec2 uTilt;
// How choppy it is, 0 to 1.
uniform float uStir;
uniform float uNight;
uniform float uPixel;

out vec4 fragColor;

const float INNER = 0.925;

float chop(vec2 p) {
  return (sin(p.x * 7.0 + uTime * 5.1) + 0.7 * sin(p.y * 9.0 - uTime * 4.3 + p.x * 4.0)
      + 0.4 * sin(p.x * 15.0 - uTime * 7.7)) * 0.022 * uStir;
}

// A studio: bright window up left, soft fill from the right.
vec3 room(vec3 r) {
  vec2 w = vec2(r.x + 0.46, r.y - 0.56);
  float pane = smoothstep(0.24, 0.19, abs(w.x)) * smoothstep(0.27, 0.22, abs(w.y));
  float bars = smoothstep(0.008, 0.022, abs(w.x)) * smoothstep(0.008, 0.022, abs(w.y));
  float fill = smoothstep(0.62, 0.95, r.x) * smoothstep(0.7, 0.0, abs(r.y + 0.1));
  return vec3(pane * bars) + vec3(0.60, 0.72, 0.88) * fill * 0.6;
}

void main() {
  vec2 p = (FlutterFragCoord().xy - 0.5 * uSize) / (0.5 * uSize.x - 1.0);
  p.y = -p.y;
  float r2 = dot(p, p);
  float r = sqrt(r2);
  float cover = smoothstep(1.0 + uPixel, 1.0 - uPixel, r);
  if (cover <= 0.0) { fragColor = vec4(0.0); return; }

  // Camera a little above, so the water's surface shows as an ellipse.
  float s = 0.342, c = 0.940;
  vec3 dir = vec3(0.0, -s, -c);
  vec3 up = vec3(0.0, c, -s);
  vec3 mid = vec3(p.x, 0.0, 0.0) + p.y * up;
  vec3 skin = mid - dir * sqrt(max(1.0 - r2, 0.0));

  vec3 col = vec3(0.0);
  float alpha = 0.0;

  float in2 = INNER * INNER - r2;
  if (in2 > 0.0) {
    float half_ = sqrt(in2);
    vec3 A = mid - dir * half_;
    vec3 B = mid + dir * half_;
    vec3 n = normalize(vec3(-uTilt.x, 1.0, -uTilt.y));
    float h = mix(-INNER, INNER, uLevel);
    float fa = dot(n, A) - h - chop(A.xz);
    float fb = dot(n, B) - h - chop(B.xz);

    // Empty part: faint glass, darker towards the far wall.
    col = mix(vec3(0.84, 0.90, 0.98), vec3(0.32, 0.40, 0.58), uNight) * 0.16;
    alpha = 0.16;

    if (fb < 0.0) {
      float t = fa > 0.0 ? fa / (fa - fb) : 0.0;
      vec3 S = mix(A, B, t);
      float path = length(B - S);

      // Deeper water is darker; light gathers opposite the window.
      vec3 water = vec3(0.66, 0.90, 1.00) * exp(-vec3(1.90, 0.74, 0.12) * path);
      vec3 far = normalize(B);
      float pool = pow(max(dot(far, normalize(vec3(0.50, -0.72, -0.20))), 0.0), 4.0);
      float web = 0.6 + 0.4 * sin(B.x * 13.0 + uTime * 1.3 + 2.0 * sin(B.z * 9.0 - uTime))
          * sin(B.z * 11.0 - uTime * 1.1 + 2.0 * sin(B.x * 7.0));
      water += vec3(0.70, 0.92, 1.0) * pool * web * 0.75;

      // Bubbles, only while it is being stirred.
      for (int i = 0; i < 9; i++) {
        float k = float(i);
        float seed = fract(sin(k * 91.7) * 4375.5);
        float rise = fract(uTime * (0.22 + 0.2 * seed) + seed * 7.0);
        vec2 at = vec2((seed * 2.0 - 1.0) * 0.55 + 0.03 * sin(uTime * 4.0 + k),
            mix(-0.85, h, rise));
        float size = 0.016 + 0.024 * fract(seed * 17.0);
        float d = length(p - at) / size;
        float shell = smoothstep(1.0, 0.75, d) * (0.25 + 0.75 * smoothstep(0.35, 0.95, d));
        water += shell * uStir * 0.7 * smoothstep(0.0, 0.15, h - at.y);
      }

      if (fa > 0.0) {
        // Looking down on the surface.
        float e = 0.02;
        vec3 wn = normalize(n + vec3(
            chop(S.xz) - chop(S.xz + vec2(e, 0.0)), 0.0,
            chop(S.xz) - chop(S.xz + vec2(0.0, e))) / e);
        vec3 rr = reflect(dir, wn);
        float fres = 0.05 + 0.95 * pow(1.0 - max(dot(-dir, wn), 0.0), 3.5);
        vec3 above = mix(vec3(0.90, 0.97, 1.0), vec3(0.38, 0.52, 0.72), uNight);
        water = mix(water * 1.18, above, fres * 0.75);
        water += pow(max(dot(rr, normalize(vec3(-0.35, 0.62, -0.70))), 0.0), 50.0) * 0.55;
        // Water climbs the glass at its edge.
        float edge = INNER - length(S);
        water += exp(-edge * edge * 1500.0) * 0.30;
      }
      col = water * mix(1.0, 0.82, uNight);
      alpha = 0.97;
      // Bright line where the surface meets the near wall.
      col += exp(-fa * fa * 2600.0) * vec3(0.45, 0.52, 0.58);
    }
  }

  // The glass itself.
  float rim = pow(r, 7.0);
  vec3 tint = mix(vec3(0.42, 0.56, 0.80), vec3(0.55, 0.68, 0.92), uNight);
  col = mix(col, tint, rim * 0.55);
  alpha = max(alpha, rim * 0.75);
  float wall = smoothstep(0.022, 0.0, abs(r - INNER));
  col += wall * 0.16;
  alpha = max(alpha, wall * 0.35);

  vec3 shine = room(vec3(p, 0.0) + vec3(0.0, 0.0, skin.z));
  shine += pow(max(1.0 - length(p - vec2(0.42, -0.60)) * 3.2, 0.0), 2.0) * 0.30;
  col += shine * 0.85;
  alpha = max(alpha, clamp(max(shine.r, shine.g), 0.0, 1.0) * 0.9);

  // Silver water.
  col = vec3(clamp(dot(col, vec3(0.45, 0.40, 0.15)), 0.0, 1.0));
  fragColor = vec4(min(col, vec3(alpha)), alpha) * cover;
}
