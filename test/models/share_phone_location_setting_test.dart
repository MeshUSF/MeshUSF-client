import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/models/app_settings.dart';

void main() {
  group('sharePhoneLocationWithRadio setting', () {
    test('is on by default', () {
      expect(AppSettings().sharePhoneLocationWithRadio, isTrue);
    });

    test('defaults to on when missing from saved settings', () {
      expect(AppSettings.fromJson({}).sharePhoneLocationWithRadio, isTrue);
    });

    test('round-trips through JSON', () {
      final off = AppSettings().copyWith(sharePhoneLocationWithRadio: false);
      final json = off.toJson();
      expect(json['share_phone_location_with_radio'], isFalse);
      expect(AppSettings.fromJson(json).sharePhoneLocationWithRadio, isFalse);
    });
  });
}
