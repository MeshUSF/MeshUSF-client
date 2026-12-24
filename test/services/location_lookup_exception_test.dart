import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/services/location_sharing_service.dart';

void main() {
  test('LocationLookupException names its failure in logs', () {
    expect(
      const LocationLookupException(
        LocationLookupFailure.unavailable,
      ).toString(),
      'LocationLookupException(unavailable)',
    );
    expect(
      const LocationLookupException(
        LocationLookupFailure.permissionDenied,
      ).toString(),
      'LocationLookupException(permissionDenied)',
    );
  });
}
