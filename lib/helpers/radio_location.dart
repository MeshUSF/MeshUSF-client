import 'package:latlong2/latlong.dart';

/// A location sent from the Location menu of a radio with MeshUSF firmware, as
/// plain text that any app can show: `POS 28.06410,-82.41330 (GPS, 12m ago)`.
class RadioLocation {
  final LatLng position;

  /// Where the radio got it from, and its age if it was not current: `GPS`,
  /// `Phone, 2h ago`, `Saved, may be old`. Empty from older firmware.
  final String source;

  const RadioLocation({required this.position, required this.source});

  static final _pattern = RegExp(
    r'^POS\s+(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)(?:\s*\(([^()]*)\))?$',
  );

  /// Null unless [text] is a location and nothing else, so that no words are
  /// lost when it is shown as a map button.
  static RadioLocation? parse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) return null;
    final latitude = double.parse(match.group(1)!);
    final longitude = double.parse(match.group(2)!);
    if (latitude.abs() > 90 || longitude.abs() > 180) return null;
    final source = (match.group(3) ?? '').trim();
    return RadioLocation(
      position: LatLng(latitude, longitude),
      source: source.isEmpty
          ? ''
          : '${source[0].toUpperCase()}${source.substring(1)}',
    );
  }
}
