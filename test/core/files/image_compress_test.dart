import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:synapse/core/files/image_compress.dart';

void main() {
  Uint8List photo(int w, int h) {
    final img.Image i = img.Image(width: w, height: h);
    for (int y = 0; y < h; y += 7) {
      for (int x = 0; x < w; x += 7) {
        i.setPixelRgb(x, y, (x * 3) % 255, (y * 5) % 255, (x + y) % 255);
      }
    }
    return img.encodePng(i);
  }

  test('a big photo comes out as a JPEG no longer than 1600 px on the long side', () {
    final CompressResult r = ImageCompress.runNow(photo(3200, 1800));
    expect(r.bytes, isNotNull);
    expect(r.contentType, ImageCompress.jpeg);
    final img.Image out = img.decodeImage(r.bytes!)!;
    expect(out.width, 1600);
    expect(out.height, 900);
  });

  test('a small picture is never made bigger in pixels', () {
    final img.Image out = img.decodeImage(ImageCompress.runNow(photo(400, 300)).bytes!)!;
    expect(out.width, 400);
  });

  test('a PDF is kept as it is; junk is refused', () {
    final Uint8List pdf = Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits);
    final CompressResult r = ImageCompress.runNow(pdf);
    expect(r.bytes, pdf);
    expect(r.extension, 'pdf');
    expect(
      ImageCompress.runNow(Uint8List.fromList(<int>[1, 2, 3])).problem,
      CompressProblem.notImage,
    );
  });
}
