import 'dart:convert';
import 'dart:io';

import 'package:faith_stream_music_app/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// The `config/<env>.json` files are passed to --dart-define-from-file.
Map<String, dynamic> load(String env) =>
    jsonDecode(File('config/$env.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  for (final env in ['dev', 'staging', 'prod']) {
    test('config/$env.json names its environment and the versioned API', () {
      final c = load(env);
      expect(c['APP_ENV'], env);
      expect(c['API_BASE_URL'], endsWith('/api/v1'));
      expect(
        c['SENTRY_DSN'],
        isA<String>(),
        reason: 'empty turns error reports off',
      );
      if (env != 'dev') {
        expect(
          c['API_BASE_URL'],
          startsWith('https://'),
          reason: 'release builds refuse plain http',
        );
      }
    });
  }

  test('a build without a config file is a production build', () {
    // Tests run without --dart-define, so these are the built-in defaults.
    expect(AppConfig.environment, 'prod');
    expect(AppConfig.isProduction, isTrue);
    expect(AppConfig.baseUrl, load('prod')['API_BASE_URL']);
  });

  test('push topics match the backend: prod unprefixed, others prefixed', () {
    expect(AppConfig.topic('android_app_update'), 'android_app_update');
    expect(
      AppConfig.topic('android_app_update', 'staging'),
      'staging_android_app_update',
    );
    expect(AppConfig.topic('ios_app_update', 'dev'), 'dev_ios_app_update');
  });
}
