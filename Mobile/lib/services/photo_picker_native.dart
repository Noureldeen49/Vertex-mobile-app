import 'package:flutter/services.dart';

Future<Uint8List?> pickVenuePhoto() =>
    const MethodChannel('vertex/photos').invokeMethod<Uint8List>('pickPhoto');
