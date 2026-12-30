import 'dart:convert';
import 'dart:io';

/// Persistent settings store for audio and haptic preferences.
/// Defaults to storing a JSON file in the system temp/app directory on VM/mobile,
/// and supports an in-memory backend for web or isolated unit tests.
class SettingsStore {
  final bool _inMemoryOnly;
  final String _filePath;
  bool _hapticsEnabled = true;
  bool _soundEnabled = true;
  bool _loaded = false;

  SettingsStore({String? filePath})
      : _inMemoryOnly = false,
        _filePath = filePath ?? _defaultPath();

  SettingsStore.memory([
    this._hapticsEnabled = true,
    this._soundEnabled = true,
  ])  : _inMemoryOnly = true,
        _filePath = '',
        _loaded = true;

  static SettingsStore instance = SettingsStore();

  static String _defaultPath() {
    try {
      return '${Directory.systemTemp.path}/seasons_user_settings.json';
    } catch (_) {
      return '';
    }
  }

  void _ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    if (_inMemoryOnly || _filePath.isEmpty) return;
    try {
      final f = File(_filePath);
      if (!f.existsSync()) return;
      final decoded = jsonDecode(f.readAsStringSync());
      if (decoded is Map<String, dynamic>) {
        if (decoded['hapticsEnabled'] is bool) {
          _hapticsEnabled = decoded['hapticsEnabled'] as bool;
        }
        if (decoded['soundEnabled'] is bool) {
          _soundEnabled = decoded['soundEnabled'] as bool;
        }
      }
    } catch (_) {
      // Fall back to defaults on unreadable or web environments.
    }
  }

  void _save() {
    if (_inMemoryOnly || _filePath.isEmpty) return;
    try {
      File(_filePath).writeAsStringSync(
        jsonEncode({
          'hapticsEnabled': _hapticsEnabled,
          'soundEnabled': _soundEnabled,
        }),
      );
    } catch (_) {
      // Ignore write failures in read-only or web sandboxes.
    }
  }

  bool get hapticsEnabled {
    _ensureLoaded();
    return _hapticsEnabled;
  }

  bool get soundEnabled {
    _ensureLoaded();
    return _soundEnabled;
  }

  void setHapticsEnabled(bool enabled) {
    _ensureLoaded();
    _hapticsEnabled = enabled;
    _save();
  }

  void setSoundEnabled(bool enabled) {
    _ensureLoaded();
    _soundEnabled = enabled;
    _save();
  }
}
