#version 460 core

#include <flutter/runtime_effect.glsl>

// Untouched steam. Coordinates are photo pixels.

// Size of the photo.
uniform vec2 uPhoto;
// Photo pixels that one repeat of the clouds takes.
uniform float uPatches;
// How far the photo is out of focus, 0 to 1.
uniform float uDeep;
uniform vec3 uTint;
// Opacity of the fog where there are no clouds, and what a full cloud adds.
uniform vec2 uFog;
// Contrast of the water, 0 for none.
uniform float uContrast;
// Photo pixels that one copy of the water takes.
uniform vec2 uWater;
// Where the steam gathers: 0 everywhere, below 0 in the middle, above 0 at the
// sides. Then the radii between which that changes, and the haze elsewhere.
uniform vec4 uGather;

uniform sampler2D uSoftPhoto;
uniform sampler2D uDeepPhoto;
uniform sampler2D uRelief;
uniform sampler2D uClouds;

out vec4 fragColor;

#include "clouds.glsl"

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = p / uPhoto;
  vec3 color =
      mix(texture(uSoftPhoto, uv).rgb, texture(uDeepPhoto, uv).rgb, uDeep);

  float fog = uFog.x + uFog.y * cloud(p / uPatches);
  color = mix(color, uTint, clamp(fog, 0.0, 1.0));

  // The water is mirrored on and on, and laid over in hard light.
  vec2 at = 1.0 - abs(mod(p / uWater, 2.0) - 1.0);
  vec3 water = clamp(
      (texture(uRelief, at).rgb - 0.5) * uContrast + 0.5, 0.0, 1.0);
  color = mix(2.0 * water * color,
              1.0 - 2.0 * (1.0 - water) * (1.0 - color),
              step(0.5, water));

  float share = abs(uGather.x);
  float outward = clamp(
      (length(uv * 2.0 - 1.0) - uGather.y) / (uGather.z - uGather.y), 0.0, 1.0);
  float gathered = uGather.x < 0.0 ? 1.0 - outward : outward;
  // Clouds make the border ragged, like the edge of a breath or of growing ice.
  gathered = mix(gathered, cloud(p / (uPatches * 1.09)), 0.3);
  float there = clamp(1.0 + (2.4 * gathered - 1.7) * share, 0.0, 1.0);
  there = mix(there, 1.0, uGather.w);

  fragColor = vec4(color * there, there);
}
