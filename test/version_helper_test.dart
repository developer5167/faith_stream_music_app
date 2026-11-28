import 'package:faith_stream_music_app/models/app_config.dart';
import 'package:faith_stream_music_app/utils/version_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

AppVersion version(int code, {bool mandatory = false}) => AppVersion(
      versionCode: code,
      versionName: '1.0.$code',
      isMandatory: mandatory,
      updateUrl: '',
      updateMessage: '',
    );

void installedBuild(String buildNumber) => PackageInfo.setMockInitialValues(
      appName: 'FaithStream',
      packageName: 'com.example.faithstream',
      version: '1.0.0',
      buildNumber: buildNumber,
      buildSignature: '',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('offers an update when the backend has a newer build', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    installedBuild('3');
    final update = await VersionHelper(AppConfig(android: version(4, mandatory: true))).getAvailableUpdate();
    expect(update?.versionCode, 4);
    expect(update?.isMandatory, isTrue);
  });

  test('no update when the installed build is current', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    installedBuild('4');
    expect(await VersionHelper(AppConfig(android: version(4))).getAvailableUpdate(), isNull);
  });

  test('no update when the installed build is newer than the backend (e.g. beta)', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    installedBuild('9');
    expect(await VersionHelper(AppConfig(android: version(4))).getAvailableUpdate(), isNull);
  });

  test('iOS uses the iOS config, not Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    installedBuild('1');
    final helper = VersionHelper(AppConfig(android: version(9), ios: version(1)));
    expect(await helper.getAvailableUpdate(), isNull);
  });

  test('no config for the platform means no update', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    installedBuild('1');
    expect(await VersionHelper(const AppConfig()).getAvailableUpdate(), isNull);
  });
}
