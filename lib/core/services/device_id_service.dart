import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Provides a persistent, installation-scoped device identifier.
///
/// The device ID is generated once via UUID v4 and persisted to the
/// application documents directory so that it remains stable across
/// app restarts and sync cycles.
class DeviceIdService {
  final Uuid _uuid;
  final Future<Directory> Function()? _docsDirProvider;
  String? _cachedDeviceId;

  DeviceIdService({
    Uuid uuid = const Uuid(),
    Future<Directory> Function()? docsDirProvider,
    String? initialDeviceId,
  }) : _uuid = uuid,
       _docsDirProvider = docsDirProvider,
       _cachedDeviceId = initialDeviceId;

  /// Retrieves or initializes the persistent device ID.
  Future<String> getDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.trim().isNotEmpty) {
      return _cachedDeviceId!;
    }

    if (Platform.environment.containsKey('FLUTTER_TEST') &&
        _docsDirProvider == null) {
      _cachedDeviceId = 'test-device-uuid-01';
      return _cachedDeviceId!;
    }

    try {
      final dir = _docsDirProvider != null
          ? await _docsDirProvider()
          : await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'device_id.txt'));

      if (await file.exists()) {
        final content = (await file.readAsString()).trim();
        if (content.isNotEmpty) {
          _cachedDeviceId = content;
          return content;
        }
      }

      // Generate new UUID and persist
      final newId = _uuid.v4();
      await file.writeAsString(newId, flush: true);
      _cachedDeviceId = newId;
      return newId;
    } catch (_) {
      // Fallback in case of storage I/O issue
      final fallback = _uuid.v4();
      _cachedDeviceId = fallback;
      return fallback;
    }
  }

  /// Sets an explicit device ID for testing or migration.
  void setExplicitDeviceId(String deviceId) {
    _cachedDeviceId = deviceId;
  }
}
