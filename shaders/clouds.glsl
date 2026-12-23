// For shaders with a uniform sampler2D uClouds.
//
// The picture of clouds is seamless, with one pixel of the next repeat around
// it, so that smoothing at the border finds the right neighbour.
const float kCloudSize = 256.0;

float cloud(vec2 at) {
  // Turned, so that the grid the clouds were made on doesn't show.
  vec2 turned = vec2(0.8253 * at.x + 0.5646 * at.y,
                     0.8253 * at.y - 0.5646 * at.x);
  return texture(uClouds,
                 (fract(turned) * kCloudSize + 1.0) / (kCloudSize + 2.0)).r;
}
