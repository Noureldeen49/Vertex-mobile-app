import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:vertex/services/field_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'large gallery photos are encoded as decodable JPEGs within the limit',
    () async {
      final random = Random(19);
      final source = image.Image(width: 820, height: 630);
      for (final pixel in source) {
        pixel.setRgb(
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
        );
      }
      final picked = image.encodePng(source, level: 0);
      expect(picked.length, greaterThan(maxFieldPhotoBytes));

      final prepared = await prepareFieldPhoto(picked);
      expect(prepared.length, lessThanOrEqualTo(maxFieldPhotoBytes));
      final decoded = image.decodeJpg(prepared)!;
      expect(decoded.width, lessThanOrEqualTo(source.width));
      expect(
        decoded.width / decoded.height,
        closeTo(source.width / source.height, 0.01),
      );
    },
  );

  test('damaged photos are rejected before updating the form', () async {
    await expectLater(
      prepareFieldPhoto(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
  });
}
