import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Verify branded Android launcher icons and assets exist across all densities', () async {
    const densities = [
      'mipmap-mdpi',
      'mipmap-hdpi',
      'mipmap-xhdpi',
      'mipmap-xxhdpi',
      'mipmap-xxxhdpi',
    ];

    // PNG signature bytes: 137, 80, 78, 71, 13, 10, 26, 10
    final pngHeader = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    for (final folder in densities) {
      final dir = Directory('android/app/src/main/res/$folder');
      expect(dir.existsSync(), isTrue, reason: 'Directory $folder must exist');

      // 1. ic_launcher.png
      final launcherFile = File('android/app/src/main/res/$folder/ic_launcher.png');
      expect(launcherFile.existsSync(), isTrue, reason: '$folder/ic_launcher.png must exist');
      final launcherBytes = launcherFile.readAsBytesSync();
      expect(launcherBytes.length, greaterThan(100));
      expect(launcherBytes.take(8).toList(), equals(pngHeader));

      // 2. ic_launcher_round.png
      final roundFile = File('android/app/src/main/res/$folder/ic_launcher_round.png');
      expect(roundFile.existsSync(), isTrue, reason: '$folder/ic_launcher_round.png must exist');
      final roundBytes = roundFile.readAsBytesSync();
      expect(roundBytes.length, greaterThan(100));
      expect(roundBytes.take(8).toList(), equals(pngHeader));

      // 3. ic_launcher_foreground.png
      final fgFile = File('android/app/src/main/res/$folder/ic_launcher_foreground.png');
      expect(fgFile.existsSync(), isTrue, reason: '$folder/ic_launcher_foreground.png must exist');
      final fgBytes = fgFile.readAsBytesSync();
      expect(fgBytes.length, greaterThan(100));
      expect(fgBytes.take(8).toList(), equals(pngHeader));
    }

    // 4. assets/app_logo.png
    final logoFile = File('assets/app_logo.png');
    expect(logoFile.existsSync(), isTrue, reason: 'assets/app_logo.png must exist');
    final logoBytes = logoFile.readAsBytesSync();
    expect(logoBytes.length, greaterThan(1000));
    expect(logoBytes.take(8).toList(), equals(pngHeader));

    // 5. Adaptive XML manifests
    expect(File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml').existsSync(), isTrue);
    expect(File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml').existsSync(), isTrue);
  });
}
