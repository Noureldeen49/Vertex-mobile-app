import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List?> pickVenuePhoto() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp'
    ..setAttribute('hidden', '');
  final selection = Completer<web.File?>();
  input.onchange = ((web.Event _) {
    if (!selection.isCompleted) selection.complete(input.files?.item(0));
  }).toJS;
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!selection.isCompleted) selection.complete(null);
    }).toJS,
  );
  web.document.body?.append(input);
  try {
    input.click();
    final file = await selection.future;
    if (file == null) return null;
    if (file.size > 8 * 1024 * 1024) {
      throw const FormatException('Choose a photo smaller than 8 MB.');
    }
    try {
      return (await file.arrayBuffer().toDart).toDart.asUint8List();
    } catch (_) {
      throw const FormatException('Could not read the selected photo.');
    }
  } finally {
    input.remove();
  }
}
