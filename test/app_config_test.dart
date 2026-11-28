import 'package:faith_stream_music_app/models/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig.fromJson', () {
    test('parses the shape the backend stores in app_configs', () {
      final config = AppConfig.fromJson({
        'android_latest_version': {
          'version_code': 7,
          'version_name': '1.2.0',
          'is_mandatory': true,
          'update_url': 'https://play.google.com/store/apps/details?id=x',
          'update_message': 'Please update',
        },
        'ios_latest_version': {'version_code': 5, 'version_name': '1.1.0'},
      });

      expect(config.android!.versionCode, 7);
      expect(config.android!.isMandatory, isTrue);
      expect(config.ios!.versionCode, 5);
    });

    test('fills safe defaults for missing fields', () {
      final v = AppVersion.fromJson({});
      expect(v.versionCode, 0);
      expect(v.versionName, '1.0.0');
      expect(v.isMandatory, isFalse);
      expect(v.updateUrl, '');
    });

    test('a platform with no config is null', () {
      final config = AppConfig.fromJson({'ios_latest_version': {'version_code': 2}});
      expect(config.android, isNull);
      expect(config.ios, isNotNull);
    });
  });
}
