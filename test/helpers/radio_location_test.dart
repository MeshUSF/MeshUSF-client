import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/helpers/radio_location.dart';

void main() {
  // What the firmware sends, from its own location_test.cpp.
  for (final (text, latitude, longitude, source) in [
    ('POS 28.06410,-82.41330 (GPS)', 28.0641, -82.4133, 'GPS'),
    (
      'POS 28.06410,-82.41330 (GPS, 12m ago)',
      28.0641,
      -82.4133,
      'GPS, 12m ago',
    ),
    ('POS 3.00000,4.00000 (phone)', 3.0, 4.0, 'Phone'),
    ('POS 3.00000,4.00000 (phone, 2h ago)', 3.0, 4.0, 'Phone, 2h ago'),
    (
      'POS -89.99999,-179.99999 (saved, may be old)',
      -89.99999,
      -179.99999,
      'Saved, may be old',
    ),
    ('POS -0.00001,0.50000 (GPS)', -0.00001, 0.5, 'GPS'),
    ('POS 28.06410,-82.41330', 28.0641, -82.4133, ''),
  ]) {
    test('reads $text', () {
      final location = RadioLocation.parse(text)!;
      expect(location.position.latitude, latitude);
      expect(location.position.longitude, longitude);
      expect(location.source, source);
    });
  }

  test('allows for a location typed by hand', () {
    expect(RadioLocation.parse(' POS 28, -82 ')!.position.latitude, 28);
  });

  for (final text in [
    'POS 91.00000,0.00000 (GPS)',
    'POS 0.00000,180.10000 (GPS)',
    'POS 28.06410,-82.41330 (GPS) at the gate',
    'My POS 28.06410,-82.41330 (GPS)',
    'POS 28.06410 (GPS)',
    'POS terminal is down',
    'POSITION 28.06410,-82.41330',
    'm:28.06410,-82.41330|Sam|poi',
    '',
  ]) {
    test('leaves "$text" alone', () {
      expect(RadioLocation.parse(text), isNull);
    });
  }
}
