#version 460 core

#include <flutter/runtime_effect.glsl>

// The steam with everything that was wiped taken out of it. What is under the
// glass must be painted already. Coordinates are photo pixels.

// The part of the photo that the steam and the mask cover: left, top, width
// and height.
uniform vec4 uPart;
// How far to look aside for the slope of the mask, as a share of its size.
uniform vec2 uAside;
// Photo pixels that one repeat of the clouds takes.
uniform float uRagged;

uniform sampler2D uSteam;
uniform sampler2D uMask;
uniform sampler2D uClouds;

out vec4 fragColor;

#include "clouds.glsl"

// Half the way over which steam turns into clear glass, how far the rim of
// water reaches out, both in units of the mask, and where the light is from.
const float kSoft = 0.19;
const float kRim = 0.24;
const vec2 kDown = vec2(0.371, 0.928);

float wiped(vec2 uv) { return texture(uMask, uv).r; }

float beyond(float edge, float value) {
  return smoothstep(edge - kSoft, edge + kSoft, value);
}

// What is left of the steam near the border of a line.
vec4 border(vec4 steam, float value, vec2 p, vec2 uv) {
  // The mask rises smoothly across the border of a line, over a width that
  // suits the line. Where exactly the steam ends there is up to the clouds.
  float edge = 0.5 + 0.28 * (cloud(p / uRagged) - 0.45);

  // The water that was wiped away lies along the border: dark where the light
  // from above enters it and bright where it leaves.
  vec2 rise = vec2(
      wiped(uv + vec2(uAside.x, 0.0)) - wiped(uv - vec2(uAside.x, 0.0)),
      wiped(uv + vec2(0.0, uAside.y)) - wiped(uv - vec2(0.0, uAside.y)));
  // Between two lines close together the mask is nearly flat, and there the
  // rims fade out. Otherwise light would meet dark in a hard cut.
  float down = dot(rise, kDown) / max(length(rise), 0.08);
  float shade = 0.35 * beyond(edge, value + kRim * max(down, 0.0));
  float light = 0.47 * beyond(edge, value + kRim * max(-down, 0.0));

  steam = mix(steam, vec4(0.125, 0.188, 0.22, 1.0), shade);
  steam = mix(steam, vec4(1.0), light);
  return steam * (1.0 - beyond(edge, value));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = (p - uPart.xy) / uPart.zw;
  float value = wiped(uv);
  vec4 steam = vec4(0.0);
  // Most of the glass is either steamy or clear, and quick to paint.
  if (value < 0.99) {
    steam = texture(uSteam, uv);
    if (value > 0.004) steam = border(steam, value, p, uv);
  }
  fragColor = steam;
}
