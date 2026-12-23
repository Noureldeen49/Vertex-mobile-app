import 'package:flutter/services.dart';

const _channel = MethodChannel('vertex/preferences');

Future<String?> readStoredThemeMode() async {
  try {
    return await _channel.invokeMethod<String>('getThemeMode');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

Future<void> saveStoredThemeMode(String mode) async {
  try {
    await _channel.invokeMethod<void>('setThemeMode', {'mode': mode});
  } on MissingPluginException {
    // No native plugin in widget tests or non-Android hosts.
  } on PlatformException {
    // Ignore storage failure; theme still switches cleanly in-memory.
  }
}
