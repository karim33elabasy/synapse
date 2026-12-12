import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Why a file could not be kept.
enum CompressProblem { notImage, tooLarge }

/// How a kind of picture is made smaller before it is uploaded.
class CompressProfile {
  const CompressProfile({
    required this.longSide,
    required this.quality,
    this.maxBytes = 2 * 1024 * 1024,
    this.keepAlpha = false,
    this.allowPdf = false,
    this.maxPdfBytes = 3 * 1024 * 1024,
  });

  /// A bill, a receipt or any paper with text: 1600 px keeps small print readable.
  static const CompressProfile document = CompressProfile(
    longSide: 1600,
    quality: 72,
    allowPdf: true,
  );

  /// A logo: small, and a transparent background stays transparent (PNG).
  static const CompressProfile logo = CompressProfile(
    longSide: 512,
    quality: 82,
    maxBytes: 512 * 1024,
    keepAlpha: true,
  );

  /// A patient's X-ray, photo or scanned paper (specs/031 W-12): 2400 px keeps detail a dentist reads, up to
  /// 4 MB (the bucket allows 5 MB), a PDF (a consent form, a lab slip) is kept as it is.
  static const CompressProfile clinical = CompressProfile(
    longSide: 2400,
    quality: 80,
    maxBytes: 4 * 1024 * 1024,
    allowPdf: true,
    maxPdfBytes: 4 * 1024 * 1024,
  );

  /// A picture for the clinic's website (wide screens need a little more).
  static const CompressProfile site = CompressProfile(
    longSide: 2000,
    quality: 76,
    maxBytes: 3 * 1024 * 1024,
    keepAlpha: true,
  );

  /// Most pixels on the long side; a smaller picture is never made bigger.
  final int longSide;

  /// JPEG quality, 1–100.
  final int quality;

  /// The result is refused above this size.
  final int maxBytes;

  /// A picture with a transparent background is kept as PNG instead of JPEG.
  final bool keepAlpha;

  /// A PDF is kept exactly as it is (up to [maxPdfBytes]).
  final bool allowPdf;
  final int maxPdfBytes;
}

/// A file made ready to keep and send, or why it could not be.
class CompressResult {
  const CompressResult.ok({
    required Uint8List this.bytes,
    required this.extension,
    required this.contentType,
    required this.originalBytes,
  }) : problem = null;

  const CompressResult.failed(CompressProblem this.problem, {this.originalBytes = 0})
    : bytes = null,
      extension = '',
      contentType = '';

  final Uint8List? bytes;

  /// `jpg`, `png` or `pdf`.
  final String extension;
  final String contentType;

  /// The size of the file as it was chosen.
  final int originalBytes;
  final CompressProblem? problem;

  bool get isOk => bytes != null;

  /// Bytes saved from the clinic's storage (0 when the file was kept as it is).
  int get savedBytes {
    final int out = bytes?.length ?? originalBytes;
    return out < originalBytes ? originalBytes - out : 0;
  }
}

/// The one place every picture passes through before it is uploaded (bills, attachments, logos, website
/// pictures): the camera's orientation applied, at most the profile's pixels on the long side (never made
/// bigger), JPEG at the profile's quality, no metadata (no GPS, no camera details). A PDF is kept as it is.
/// It works on every platform, the web build included (pure Dart).
abstract class ImageCompress {
  static const String jpeg = 'image/jpeg';
  static const String png = 'image/png';
  static const String pdf = 'application/pdf';

  /// The content type a stored file is sent with, read from its name.
  static String contentTypeOf(String path) {
    final String p = path.toLowerCase();
    if (p.endsWith('.pdf')) {
      return pdf;
    }
    if (p.endsWith('.png')) {
      return png;
    }
    if (p.endsWith('.webp')) {
      return 'image/webp';
    }
    return jpeg;
  }

  static bool isPdf(Uint8List b) =>
      b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46;

  /// Off the screen's thread where the platform has one (decoding a 12 MP picture takes a while).
  static Future<CompressResult> run(
    Uint8List bytes, {
    CompressProfile profile = CompressProfile.document,
  }) => compute(_runArgs, (bytes, profile));

  static CompressResult _runArgs((Uint8List, CompressProfile) a) => runNow(a.$1, profile: a.$2);

  /// The same, on the calling thread (tests, isolates).
  static CompressResult runNow(
    Uint8List bytes, {
    CompressProfile profile = CompressProfile.document,
  }) {
    if (isPdf(bytes)) {
      if (!profile.allowPdf) {
        return CompressResult.failed(CompressProblem.notImage, originalBytes: bytes.length);
      }
      if (bytes.length > profile.maxPdfBytes) {
        return CompressResult.failed(CompressProblem.tooLarge, originalBytes: bytes.length);
      }
      return CompressResult.ok(
        bytes: bytes,
        extension: 'pdf',
        contentType: pdf,
        originalBytes: bytes.length,
      );
    }
    img.Image? image;
    try {
      image = img.decodeImage(bytes);
    } on Object {
      image = null;
    }
    if (image == null) {
      return CompressResult.failed(CompressProblem.notImage, originalBytes: bytes.length);
    }
    image = img.bakeOrientation(image);
    final int long = image.width > image.height ? image.width : image.height;
    if (long > profile.longSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: profile.longSide, interpolation: img.Interpolation.average)
          : img.copyResize(
              image,
              height: profile.longSide,
              interpolation: img.Interpolation.average,
            );
    }
    // No metadata leaves the PC (the orientation is already applied to the pixels).
    image.exif = img.ExifData();
    final bool alpha = profile.keepAlpha && _hasTransparency(image);
    final Uint8List out = alpha
        ? img.encodePng(image, level: 9)
        : img.encodeJpg(_flatten(image), quality: profile.quality);
    if (out.length > profile.maxBytes) {
      return CompressResult.failed(CompressProblem.tooLarge, originalBytes: bytes.length);
    }
    return CompressResult.ok(
      bytes: out,
      extension: alpha ? 'png' : 'jpg',
      contentType: alpha ? png : jpeg,
      originalBytes: bytes.length,
    );
  }

  /// A transparent picture saved as JPEG gets a white background (not black).
  static img.Image _flatten(img.Image image) {
    if (!image.hasAlpha) {
      return image;
    }
    final img.Image white = img.Image(width: image.width, height: image.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    return img.compositeImage(white, image);
  }

  /// Whether any sampled pixel is see-through (a full scan of a big picture is not needed).
  static bool _hasTransparency(img.Image image) {
    if (!image.hasAlpha) {
      return false;
    }
    final int stepX = image.width > 64 ? image.width ~/ 64 : 1;
    final int stepY = image.height > 64 ? image.height ~/ 64 : 1;
    for (int y = 0; y < image.height; y += stepY) {
      for (int x = 0; x < image.width; x += stepX) {
        if (image.getPixel(x, y).aNormalized < 0.98) {
          return true;
        }
      }
    }
    return false;
  }

  /// "1.8 MB", "240 KB": a size in plain words (Western digits).
  static String sizeText(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).ceil()} KB';
  }
}
