import 'package:web/web.dart' as web;

const _key = 'vertex_theme_mode';

Future<String?> readStoredThemeMode() async {
  try {
    return web.window.localStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

Future<void> saveStoredThemeMode(String mode) async {
  try {
    web.window.localStorage.setItem(_key, mode);
  } catch (_) {
    // Ignore storage quota/privacy-mode errors; theme still works in-memory.
  }
}
