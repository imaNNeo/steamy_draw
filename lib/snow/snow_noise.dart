import 'dart:math';
import 'dart:typed_data';

/// Seamless soft noise between 0 and 1, [size] by [size].
///
/// [octaves] are the number of bumps across and how strong they are.
Float32List softNoise(int size, List<(int, double)> octaves, int seed) {
  final random = Random(seed);
  final noise = Float32List(size * size);
  for (final (bumps, strength) in octaves) {
    final grid = [
      for (var i = 0; i < bumps * bumps; i++) random.nextDouble() - 0.5,
    ];
    double at(int x, int y) => grid[(y % bumps) * bumps + x % bumps];
    for (var y = 0; y < size; y++) {
      final v = y * bumps / size;
      final row = v.floor();
      final fy = _ease(v - row);
      for (var x = 0; x < size; x++) {
        final u = x * bumps / size;
        final column = u.floor();
        final fx = _ease(u - column);
        final top = at(column, row) * (1 - fx) + at(column + 1, row) * fx;
        final bottom =
            at(column, row + 1) * (1 - fx) + at(column + 1, row + 1) * fx;
        noise[y * size + x] += (top * (1 - fy) + bottom * fy) * strength;
      }
    }
  }
  var low = double.infinity, high = -double.infinity;
  for (final value in noise) {
    low = min(low, value);
    high = max(high, value);
  }
  for (var i = 0; i < noise.length; i++) {
    noise[i] = (noise[i] - low) / (high - low);
  }
  return noise;
}

double _ease(double t) => t * t * (3 - 2 * t);
