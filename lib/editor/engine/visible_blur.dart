import 'dart:math';
import 'dart:ui';

/// A mask blur of [sigma] that shows at any size.
///
/// Skia draws nothing at all when a mask blur comes out at a third of a real
/// pixel or less, so it never gets that fine. [scale] is how many real pixels
/// one unit of the canvas takes.
MaskFilter visibleBlur(double sigma, {required double scale}) =>
    MaskFilter.blur(BlurStyle.normal, visibleSigma(sigma, scale: scale));

/// The sigma that [visibleBlur] uses.
double visibleSigma(double sigma, {required double scale}) =>
    max(sigma, 0.4 / scale);
