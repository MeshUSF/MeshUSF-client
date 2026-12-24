import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../connector/meshcore_connector.dart';
import '../utils/platform_info.dart';

enum LocationLookupFailure { permissionDenied, serviceDisabled, unavailable }

class LocationLookupException implements Exception {
  final LocationLookupFailure failure;

  const LocationLookupException(this.failure);

  @override
  String toString() => 'LocationLookupException(${failure.name})';
}

class SharedCoordinates {
  final double latitude;
  final double longitude;

  const SharedCoordinates({required this.latitude, required this.longitude});
}

class LocationSharingService {
  const LocationSharingService._();

  static const _maxCachedPositionAge = Duration(seconds: 60);
  static const _maxCachedAccuracyMeters = 50.0;
  static const _lookupTimeout = Duration(seconds: 10);

  static Future<SharedCoordinates> getCurrentCoordinates(
    MeshCoreConnector connector,
  ) async {
    final manual = connector.manualLocation;
    if (manual != null) {
      return SharedCoordinates(
        latitude: manual.latitude,
        longitude: manual.longitude,
      );
    }
    final radioLatitude = connector.selfLatitude;
    final radioLongitude = connector.selfLongitude;
    if (connector.isConnected &&
        connector.hasGps &&
        !connector.radioHasPhoneLocation &&
        connector.hasValidLocation(radioLatitude, radioLongitude)) {
      return SharedCoordinates(
        latitude: radioLatitude!,
        longitude: radioLongitude!,
      );
    }

    var lookupExpired = false;
    try {
      // Bound the whole operation independently of the browser plugin's timeout.
      return await (() async {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw const LocationLookupException(
            LocationLookupFailure.serviceDisabled,
          );
        }
        if (lookupExpired) throw TimeoutException('Location lookup expired');

        if (!kIsWeb) {
          var permission = await Geolocator.checkPermission();
          if (lookupExpired) throw TimeoutException('Location lookup expired');
          if (permission == LocationPermission.denied) {
            permission = await Geolocator.requestPermission();
          }
          if (permission == LocationPermission.denied ||
              permission == LocationPermission.deniedForever) {
            throw const LocationLookupException(
              LocationLookupFailure.permissionDenied,
            );
          }
        }

        if (lookupExpired) throw TimeoutException('Location lookup expired');
        final requestStartedAt = DateTime.now();
        var position = await Geolocator.getCurrentPosition(
          locationSettings: kIsWeb
              ? WebSettings(
                  accuracy: LocationAccuracy.high,
                  maximumAge: _maxCachedPositionAge,
                  timeLimit: _lookupTimeout,
                )
              : const LocationSettings(
                  accuracy: LocationAccuracy.high,
                  timeLimit: _lookupTimeout,
                ),
        );
        if (lookupExpired) throw TimeoutException('Location lookup expired');

        if (kIsWeb) {
          final cacheAge = DateTime.now().difference(position.timestamp);
          final isFresh =
              !position.timestamp.isBefore(requestStartedAt) &&
              !cacheAge.isNegative;
          final isReusable =
              !cacheAge.isNegative &&
              cacheAge <= _maxCachedPositionAge &&
              position.accuracy.isFinite &&
              position.accuracy > 0 &&
              position.accuracy <= _maxCachedAccuracyMeters &&
              _isValidCoordinates(position.latitude, position.longitude);
          if (!isFresh && !isReusable) {
            position = await Geolocator.getCurrentPosition(
              locationSettings: WebSettings(
                accuracy: LocationAccuracy.high,
                maximumAge: Duration.zero,
                timeLimit: _lookupTimeout,
              ),
            );
          }
        }

        if (!_isValidCoordinates(position.latitude, position.longitude)) {
          throw const LocationLookupException(
            LocationLookupFailure.unavailable,
          );
        }
        final manual = connector.manualLocation;
        if (manual != null) {
          return SharedCoordinates(
            latitude: manual.latitude,
            longitude: manual.longitude,
          );
        }
        return SharedCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      })().timeout(
        _lookupTimeout,
        onTimeout: () {
          lookupExpired = true;
          throw TimeoutException('Location lookup expired');
        },
      );
    } on LocationServiceDisabledException {
      throw const LocationLookupException(
        LocationLookupFailure.serviceDisabled,
      );
    } on PermissionDeniedException {
      throw const LocationLookupException(
        LocationLookupFailure.permissionDenied,
      );
    } on TimeoutException {
      throw const LocationLookupException(LocationLookupFailure.unavailable);
    } on PositionUpdateException {
      throw const LocationLookupException(LocationLookupFailure.unavailable);
    } on PlatformException {
      throw const LocationLookupException(LocationLookupFailure.unavailable);
    }
  }

  static const _radioLookupTimeout = Duration(seconds: 30);

  // The radio presents what it gets as current. A computer stays put and can be
  // slow to find itself; a phone moves.
  static Duration get _maxLastKnownAge => PlatformInfo.isDesktop
      ? const Duration(minutes: 30)
      : const Duration(minutes: 5);

  /// The device's own position, for keeping the radio updated. More
  /// forgiving than [getCurrentCoordinates]: medium accuracy, a longer time
  /// limit, and the last known position (up to [_maxLastKnownAge] old) when
  /// no fresh fix arrives. Desktops locate by Wi-Fi, which can be slow.
  static Future<SharedCoordinates> getDeviceCoordinatesForRadio() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationLookupException(
        LocationLookupFailure.serviceDisabled,
      );
    }
    if (!kIsWeb) {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationLookupException(
          LocationLookupFailure.permissionDenied,
        );
      }
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _radioLookupTimeout,
        ),
      );
      if (_isValidCoordinates(position.latitude, position.longitude)) {
        return SharedCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      }
    } on TimeoutException {
      // Fall through to the last known position.
    } on PositionUpdateException {
      // Fall through to the last known position.
    }
    final last = await _recentLastKnownCoordinates();
    if (last != null) return last;
    throw const LocationLookupException(LocationLookupFailure.unavailable);
  }

  static Future<SharedCoordinates?> _recentLastKnownCoordinates() async {
    if (kIsWeb) return null;
    final last = await Geolocator.getLastKnownPosition();
    if (last == null ||
        DateTime.now().difference(last.timestamp) > _maxLastKnownAge ||
        !_isValidCoordinates(last.latitude, last.longitude)) {
      return null;
    }
    return SharedCoordinates(
      latitude: last.latitude,
      longitude: last.longitude,
    );
  }

  static bool _isValidCoordinates(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}
