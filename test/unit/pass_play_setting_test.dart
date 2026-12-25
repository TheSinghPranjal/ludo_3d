import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/core/settings/app_settings.dart';

void main() {
  test('pass-the-device screen is off unless switched on', () {
    expect(const AppSettings().passPlayPrivacy, isFalse);
    // Settings saved by earlier versions, where it was on by default.
    expect(AppSettings.fromJson({'passPlayPrivacy': true}).passPlayPrivacy, isFalse);
    final on = const AppSettings().copyWith(passPlayPrivacy: true);
    expect(AppSettings.fromJson(on.toJson()).passPlayPrivacy, isTrue);
  });
}
