/// Build identity, kept in one place.
///
/// [version] and [buildNumber] must match `version:` in pubspec.yaml.
/// `test/app_info_test.dart` asserts that, because a Settings screen quietly
/// reporting the wrong version turns every beta bug report into a guess.
class AppInfo {
  AppInfo._();

  static const version = '0.3.0';
  static const buildNumber = 4;

  static const displayVersion = '$version ($buildNumber)';

  /// Shown on the licences page. Covers every model the catalogue can offer,
  /// so it stays true whichever one a build is set up to download.
  static const modelAttribution =
      'Some versions can download an AI model that runs on the phone. Gemma is '
      'provided by Google under the Gemma Terms of Use. Qwen2.5-1.5B is '
      'provided by Alibaba Cloud under the Apache License 2.0. Vyuhbhed is not '
      'affiliated with or endorsed by Google or Alibaba Cloud.';
}
