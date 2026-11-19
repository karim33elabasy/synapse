import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Why a picture could not be kept.
enum PhotoShrinkProblem { notImage, tooLarge }

/// A picture made small enough to keep and send, or why it could not be.
class PhotoShrinkResult {
  const PhotoShrinkResult.ok(Uint8List this.bytes) : problem = null;

  const PhotoShrinkResult.failed(PhotoShrinkProblem this.problem) : bytes = null;

  /// JPEG bytes.
  final Uint8List? bytes;
  final PhotoShrinkProblem? problem;
}

/// Shrinks a photo of a bill before it is kept (specs/014 R7): the camera's orientation applied, at
/// most [longSide] pixels on the long side, JPEG at [quality]. A result over [maxBytes] is refused.
abstract class PhotoShrink {
  static const int longSide = 1600;
  static const int quality = 80;
  static const int maxBytes = 2 * 1024 * 1024;

  /// Off the screen's thread (decoding a 12 MP picture takes a while).
  static Future<PhotoShrinkResult> shrink(Uint8List bytes) => compute(shrinkNow, bytes);

  /// The same, on the calling thread (tests, isolates).
  static PhotoShrinkResult shrinkNow(Uint8List bytes) {
    img.Image? image;
    try {
      image = img.decodeImage(bytes);
    } on Object {
      image = null;
    }
    if (image == null) {
      return const PhotoShrinkResult.failed(PhotoShrinkProblem.notImage);
    }
    image = img.bakeOrientation(image);
    final int long = image.width > image.height ? image.width : image.height;
    if (long > longSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: longSide, interpolation: img.Interpolation.average)
          : img.copyResize(image, height: longSide, interpolation: img.Interpolation.average);
    }
    final Uint8List out = img.encodeJpg(image, quality: quality);
    if (out.length > maxBytes) {
      return const PhotoShrinkResult.failed(PhotoShrinkProblem.tooLarge);
    }
    return PhotoShrinkResult.ok(out);
  }
}
