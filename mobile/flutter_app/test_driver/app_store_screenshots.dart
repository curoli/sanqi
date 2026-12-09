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
  final width = int.parse(env['SANQI_SCREENSHOT_WIDTH']!);
  final height = int.parse(env['SANQI_SCREENSHOT_HEIGHT']!);
  final localeArg = env['SANQI_SCREENSHOT_LOCALES'] ?? '';
  final locales = localeArg.isEmpty ? _locales : localeArg.split(',').toSet();
  if (!_locales.containsAll(locales)) {
    throw ArgumentError.value(localeArg, 'SANQI_SCREENSHOT_LOCALES');
  }
  final expected = {
    for (final locale in locales)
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
      // Use the bytes captured during the verified test frame. The host
      // callback can run after Flutter has replaced it with "Test finished".
      final source = File('${output.path}/$name.png');
      await source.writeAsBytes(bytes);
      try {
        final conversion = await Process.run('sips', [
          '-s',
          'format',
          'jpeg',
          '-s',
          'formatOptions',
          'best',
          source.path,
          '--out',
          file.path,
        ]);
        if (conversion.exitCode != 0) {
          stderr.writeln(conversion.stderr);
          return false;
        }
      } finally {
        await source.delete();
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
