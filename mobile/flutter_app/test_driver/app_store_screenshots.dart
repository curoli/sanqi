import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

const _locales = {
  'en-US',
  'de-DE',
  'id',
  'ar-SA',
  'zh-Hans',
  'es-ES',
  'tr',
  'hi',
  'fr-FR',
  'bn-BD',
  'pt-PT',
  'ur-PK',
  'ru',
  'ja',
};

const _scenes = {
  '01-opening',
  '02-example-move',
  '03-computer-move',
  '04-game-over',
};

Future<void> main() async {
  final env = Platform.environment;
  final output = Directory(env['SANQI_SCREENSHOT_OUTPUT']!);
  final simulator = env['SANQI_SIMULATOR_ID']!;
  final width = int.parse(env['SANQI_SCREENSHOT_WIDTH']!);
  final height = int.parse(env['SANQI_SCREENSHOT_HEIGHT']!);
  final expected = {
    for (final locale in _locales)
      for (final scene in _scenes) '$locale/$scene',
  };
  final captured = <String>{};
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      if (!expected.contains(name) || captured.contains(name)) {
        stderr.writeln('Unexpected or duplicate screenshot: $name');
        return false;
      }
      if (bytes.isEmpty) return false;
      final file = File('${output.path}/$name.jpg');
      await file.parent.create(recursive: true);
      // The Flutter screenshot signals that the verified scene has rendered.
      // Capture the complete simulator display, including the status bar.
      final screenshot = await Process.run('xcrun', [
        'simctl',
        'io',
        simulator,
        'screenshot',
        '--type=jpeg',
        file.path,
      ]);
      if (screenshot.exitCode != 0) {
        stderr.writeln(screenshot.stderr);
        return false;
      }
      final size = await Process.run('sips', [
        '-g',
        'pixelWidth',
        '-g',
        'pixelHeight',
        file.path,
      ]);
      final info = size.stdout as String;
      if (size.exitCode != 0 ||
          !info.contains('pixelWidth: $width\n') ||
          !info.contains('pixelHeight: $height\n')) {
        stderr.writeln('Unexpected screenshot dimensions for $name: $info');
        return false;
      }
      captured.add(name);
      stdout.writeln(file.path);
      return true;
    },
    responseDataCallback: (_) {
      final missing = expected.difference(captured);
      if (missing.isNotEmpty) {
        throw StateError(
          'Missing App Store screenshots: ${missing.join(', ')}',
        );
      }
    },
  );
}
