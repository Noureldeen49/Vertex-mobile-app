import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

const maxFieldPhotos = 3;
const maxFieldPhotoBytes = 200 * 1024;

Future<Uint8List> prepareFieldPhoto(Uint8List input) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(input);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        if (width * height > 50 * 1000 * 1000) {
          throw const FormatException('Choose a photo under 50 megapixels.');
        }
        if (math.max(width, height) <= 1200) return const ui.TargetImageSize();
        return width >= height
            ? const ui.TargetImageSize(width: 1200)
            : const ui.TargetImageSize(height: 1200);
      },
    );
    try {
      final frame = (await codec.getNextFrame()).image;
      try {
        final pixels = await frame.toByteData();
        if (pixels == null) {
          throw const FormatException('Could not read the photo.');
        }
        return await compute(_encode, (pixels, frame.width, frame.height));
      } finally {
        frame.dispose();
      }
    } finally {
      codec.dispose();
    }
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException('Choose a valid JPEG, PNG, or WebP photo.');
  }
}

Uint8List _encode((ByteData, int, int) frame) {
  final (pixels, width, height) = frame;
  final raster = image.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
  );
  for (final maxEdge in [1200, 800, 520, 320]) {
    final longest = math.max(width, height);
    final sized = longest > maxEdge
        ? image.copyResize(
            raster,
            width: width >= height ? maxEdge : null,
            height: height > width ? maxEdge : null,
            interpolation: image.Interpolation.average,
          )
        : raster;
    final jpeg = image.encodeJpg(sized, quality: 82);
    if (jpeg.length <= maxFieldPhotoBytes) return jpeg;
  }
  throw const FormatException('Choose a smaller field photo.');
}
