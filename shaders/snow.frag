#version 460 core

#include <flutter/runtime_effect.glsl>

// Snow with real thickness lying on a photo. Coordinates are screen pixels.
//
// The snow is a field of heights. Each pixel looks into it from an angle, finds
// where it meets the snow, and lights that spot. So a wiped line has walls that
// can be seen, and that throw their shadow on what is under them.

uniform vec2 uSize;
// Where the photo is: left, top, width and height.
uniform vec4 uPhotoPlace;
// Screen pixels that one cell of the field takes, and that a height of 1 takes.
uniform float uCell;
uniform float uTall;
// Where the eye is, sideways, 0 for straight ahead.
uniform vec2 uEye;
// Roughness of the surface, glitter, how fast snow gets opaque with thickness,
// and how wet the glass is that was wiped.
uniform vec4 uLook;
// How bright the photo is, 0 to 1.
uniform float uDay;
// How icy the snow is: 0 for flakes, 1 for a crust of crystals.
uniform float uIce;

// Height in red, its slope across in green and down in blue.
uniform sampler2D uField;
uniform sampler2D uPhoto;
uniform sampler2D uSoftPhoto;
// Soft noise in red, and its slope across in green and down in blue.
uniform sampler2D uNoise;

out vec4 fragColor;

// From the upper left, low enough to throw shadows.
const vec3 kLight = vec3(-0.50, -0.62, 0.605);
const float kNoise = 256.0;
const int kSteps = 14;
const int kShadowSteps = 9;

float tall(vec2 p) { return texture(uField, p / uSize).r; }

vec4 noise(vec2 at) { return texture(uNoise, fract(at / kNoise)); }

vec3 photo(vec2 p) {
  return texture(uPhoto, (p - uPhotoPlace.xy) / uPhotoPlace.zw).rgb;
}

vec3 softPhoto(vec2 p) {
  return texture(uSoftPhoto, (p - uPhotoPlace.xy) / uPhotoPlace.zw).rgb;
}

// Crystals next to each other, each turned its own way. Gives the way in x and
// y, and how near the border to the next one is in z, 0 to 1.
vec3 crystal(vec2 p) {
  vec2 at = floor(p);
  vec2 within = p - at;
  float nearest = 9.0, second = 9.0;
  vec2 turned = vec2(0.0);
  for (int y = -1; y <= 1; y++) {
    for (int x = -1; x <= 1; x++) {
      vec2 cell = vec2(float(x), float(y));
      vec4 any = texture(uNoise, (mod((at + cell) * 7.0, kNoise) + 0.5) / kNoise);
      vec2 random = fract(any.rg * vec2(13.7, 9.3));
      vec2 way = cell + random - within;
      float far = dot(way, way);
      if (far < nearest) {
        second = nearest;
        nearest = far;
        turned = fract(any.br * vec2(17.1, 11.9)) - 0.5;
      } else if (far < second) {
        second = far;
      }
    }
  }
  return vec3(turned, 1.0 - clamp((sqrt(second) - sqrt(nearest)) * 5.0, 0.0, 1.0));
}

// The glass with the photo behind it, and drops of melted snow on it.
vec3 wetGlass(vec2 p) {
  vec2 bend = (noise(p * 0.21).gb - 0.5) * 7.0 * uLook.w;
  vec3 color = photo(p + bend);
  vec2 cell = floor(p / 13.0);
  vec4 any = texture(uNoise, (mod(cell * 5.0, kNoise) + 0.5) / kNoise);
  vec2 random = fract(any.rb * vec2(23.3, 15.1));
  float size = fract(any.g * 19.7);
  float radius = 1.0 + 3.6 * size * size;
  vec2 off = p - (cell + 0.36 + 0.28 * random) * 13.0;
  off.x *= 1.12;
  float far = length(off) / radius;
  if (far < 1.0 && fract(any.r * 37.0) < 0.55 * uLook.w) {
    // A drop shows what is behind it upside down.
    vec3 through = photo(p - off * 7.0) * (1.15 - 0.55 * dot(off / radius, vec2(-0.3, -0.8)) * -1.0);
    through += 0.75 * smoothstep(0.42, 0.1, length(off / radius - vec2(-0.32, -0.42)));
    color = mix(color, through, smoothstep(1.0, 0.72, far));
  }
  return color;
}

void main() {
  vec2 p = FlutterFragCoord().xy;

  // Snow that is nearer to the eye appears further out.
  vec2 lean = ((p / uSize - 0.5) * 0.55 + uEye) * uTall;
  float z = 1.0;
  float above = 1.0 - tall(p - lean);
  if (above > 0.0) {
    for (int i = 1; i <= kSteps; i++) {
      float next = 1.0 - float(i) / float(kSteps);
      float gap = next - tall(p - lean * next);
      if (gap <= 0.0) {
        z = mix(next, z, gap / min(gap - above, -0.0001));
        break;
      }
      above = gap;
      z = next;
    }
  }
  vec2 q = p - lean * z;
  vec4 field = texture(uField, q / uSize);
  float height = field.r;

  vec4 coarse = noise(q * 0.83);
  vec4 fine = noise(q * 2.6 + 71.0);

  // Shadow of whatever stands between here and the light.
  vec2 toLight = kLight.xy / kLight.z * uTall;
  float lit = 1.0;
  float from = z + 0.012;
  for (int i = 1; i <= kShadowSteps; i++) {
    float up = (float(i) - 0.6 * fine.g) / float(kShadowSteps) * 0.5;
    float over = tall(q + toLight * up) - from - up;
    lit = min(lit, 1.0 - over / (0.035 + up * 0.35));
  }
  lit = clamp(lit, 0.0, 1.0);

  // Less of the sky reaches down into a groove.
  float walls = 0.0;
  float reach = uTall * 0.30;
  walls += max(0.0, tall(q + vec2(reach, 0.0)) - z);
  walls += max(0.0, tall(q - vec2(reach, 0.0)) - z);
  walls += max(0.0, tall(q + vec2(0.0, reach)) - z);
  walls += max(0.0, tall(q - vec2(0.0, reach)) - z);
  walls += max(0.0, tall(q + vec2(reach, reach) * 0.5) - z);
  walls += max(0.0, tall(q - vec2(reach, reach) * 0.5) - z);
  float open = 1.0 / (1.0 + walls * 0.75);

  // The photo under the snow.
  vec3 glass = uLook.w > 0.0 ? wetGlass(p) : photo(p);
  glass *= mix(0.40, 1.0, lit) * mix(0.6, 1.0, open);

  // Slope of the snow, and of the grains on it. Where it was broken, it is
  // much rougher than where it fell.
  vec2 slope = (field.gb - 0.50196) * uTall / uCell;
  float broken = smoothstep(0.25, 1.1, length(slope));
  vec2 grain = (coarse.gb - 0.5) * mix(0.35, 1.5, broken) +
               (fine.gb - 0.5) * mix(0.75, 1.1, broken);
  vec3 normal = normalize(vec3(-slope - grain * uLook.x, 1.0));

  vec3 behind = softPhoto(q);
  float sun = clamp((dot(normal, kLight) + 0.30) / 1.30, 0.0, 1.0);
  // Shadows on snow are blue, because only the sky lights them.
  vec3 key = mix(vec3(0.88, 0.90, 0.98), vec3(1.0, 0.975, 0.93), uDay);
  vec3 sky = mix(vec3(0.35, 0.43, 0.60), vec3(0.48, 0.57, 0.74), uDay);
  vec3 snow = key * sun * lit * 0.88 + sky * open * (0.55 + 0.45 * normal.z) * 0.72;
  // Light gets into snow and comes out again a bit further on.
  snow += vec3(0.09, 0.15, 0.23) * (1.0 - sun * lit) * open;
  // It takes on some of the colours around it.
  snow += behind * 0.07;
  snow *= 0.95 + 0.08 * fine.r;

  // A few grains are turned just right to flash, others when the eye moves.
  vec2 spot = floor(q / 1.5);
  vec4 grit = texture(uNoise, (mod(spot, kNoise) + 0.5) / kNoise);
  float turn = fract(grit.r * 47.0 + dot(uEye, grit.gb - 0.5) * 22.0);
  float flash = smoothstep(0.955, 1.0, turn) * step(0.7, fract(grit.g * 31.0));
  snow += flash * uLook.y * (0.2 + 0.8 * lit) * 0.6;

  // Thin snow lets the photo shine through.
  float cover = 1.0 - exp(-max(0.0, height - 0.006 - 0.022 * fine.r) * uLook.z);

  if (uIce > 0.0) {
    // Two sizes of crystals, bent a little so that they don't look laid out.
    vec2 at = q + (coarse.gb - 0.5) * 7.0 + (fine.gb - 0.5) * 3.0;
    vec3 large = crystal(at / 19.0);
    vec3 small = crystal(at / 6.0 + 31.0);
    vec2 facet = large.xy * 0.42 + small.xy * 0.34 + (fine.gb - 0.5) * 0.25;
    vec3 face = normalize(vec3(-slope * 0.8 - facet, 1.0));
    // Each bends the light its own way.
    vec3 through = photo(q + facet * 34.0) * 0.4 + softPhoto(q + facet * 60.0) * 0.6;
    // Air is caught along the borders and in clouds, and looks white.
    vec4 cloudy = noise(q * 0.16 + 17.0);
    float seam = max(large.z * large.z * 0.8, small.z * 0.35);
    float frost = clamp(0.20 + 0.20 * seam + 0.75 * cloudy.r * cloudy.r + 0.45 * broken +
                        0.25 * (fine.r - 0.5) + (height - 0.2) * 1.1, 0.0, 1.0);
    float side = clamp(dot(face, kLight) + 0.40, 0.0, 1.3);
    vec3 ice = through * (0.75 + 0.35 * side) + sky * (0.14 + 0.16 * side);
    ice = mix(ice, snow * (0.86 + 0.15 * side), frost);
    // Only the odd crystal faces the light.
    float glare = clamp(dot(face, normalize(kLight + vec3(uEye * 0.8, 1.4))), 0.0, 1.0);
    ice += pow(glare, 90.0) * lit * key * 0.5 * step(0.45, fract(large.x * 13.0 + small.y * 7.0));
    snow = mix(snow, ice, uIce);
  }

  vec3 color = mix(glass, snow, cover);
  color += behind * 0.3 * cover * (1.0 - cover);
  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
