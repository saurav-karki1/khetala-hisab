import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';

void main() {
  group('DeviceIdService Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('device_id_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('generates and persists device ID on first call', () async {
      final service = DeviceIdService(docsDirProvider: () async => tempDir);

      final id1 = await service.getDeviceId();
      expect(id1.isNotEmpty, isTrue);

      final file = File('${tempDir.path}/device_id.txt');
      expect(await file.exists(), isTrue);
      expect((await file.readAsString()).trim(), equals(id1));

      // Second service instance should read the exact same ID
      final service2 = DeviceIdService(docsDirProvider: () async => tempDir);
      final id2 = await service2.getDeviceId();
      expect(id2, equals(id1));
    });

    test('supports explicit device ID override', () async {
      final service = DeviceIdService();
      service.setExplicitDeviceId('test-device-uuid-1234');

      final id = await service.getDeviceId();
      expect(id, equals('test-device-uuid-1234'));
    });
  });
}
