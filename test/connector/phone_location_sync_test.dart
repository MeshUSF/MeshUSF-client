import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/connector/meshcore_protocol.dart';
import 'package:meshusf/services/location_sharing_service.dart';
import 'package:meshusf/services/map_location_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int> _uint32(int v) => [for (var i = 0; i < 4; i++) v >> 8 * i & 0xFF];

/// Talks to a pretend radio that stores the location it is given, like the
/// real one, unless its own GPS has a fix.
class _Connector extends MeshCoreConnector {
  final bool gps;
  (double, double)? fix;
  (double, double) stored = (0, 0);
  final received = <(double, double)>[];

  _Connector({this.gps = false});

  @override
  bool get isConnected => true;

  @override
  Future<void> sendFrame(
    Uint8List data, {
    String? channelSendQueueId,
    bool expectsGenericAck = false,
    bool waitForGenericAck = false,
  }) async {
    if (data.first == cmdSetAdvertLatLon) {
      final reader = BufferReader(data)..skipBytes(1);
      stored = (reader.readInt32LE() / 1e6, reader.readInt32LE() / 1e6);
      received.add(stored);
    } else if (data.first == cmdAppStart) {
      Timer(const Duration(milliseconds: 50), reportSelf);
    }
  }

  void reportSelf() {
    final (lat, lon) = fix ?? stored;
    handleFrameForTest([
      ...[respCodeSelfInfo, 1, 22, 22],
      ...List.generate(32, (i) => i + 1),
      ..._uint32((lat * 1e6).round()),
      ..._uint32((lon * 1e6).round()),
      ...[0, 0, 0, 0],
      ..._uint32(910525000),
      ..._uint32(62500),
      ...[7, 5],
      ...utf8.encode('Sam'),
      0,
    ]);
  }

  Future<void> plugIn() async {
    handleFrameForTest([
      respCodeCustomVars,
      ...utf8.encode(gps ? 'gps:1' : 'gps:0'),
      0,
    ]);
    await refreshDeviceInfo();
  }
}

class _Phone extends GeolocatorPlatform {
  final updates = StreamController<Position>.broadcast();
  double latitude = 28.0641;
  bool lost = false;
  Position? lastKnown;
  Duration lookupTime = Duration.zero;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    if (lookupTime > Duration.zero) await Future<void>.delayed(lookupTime);
    if (lost) throw const PositionUpdateException('lost');
    return at(DateTime.now());
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => lastKnown;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      updates.stream;

  Position at(DateTime time) => Position(
    latitude: latitude,
    longitude: -82.4133,
    timestamp: time,
    accuracy: 10,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

void main() {
  late GeolocatorPlatform original;
  late _Phone phone;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
    original = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = phone = _Phone();
  });
  tearDown(() => GeolocatorPlatform.instance = original);

  const minutes5 = Duration(minutes: 5);
  Future<_Connector> connect(WidgetTester tester, {required bool gps}) async {
    final connector = _Connector(gps: gps);
    await connector.plugIn();
    await tester.pump(const Duration(seconds: 1));
    return connector;
  }

  for (final gps in [false, true]) {
    final radio = 'a radio with${gps ? ' GPS but no signal' : 'out GPS'}';

    testWidgets('$radio gets the phone location on connecting', (tester) async {
      final connector = await connect(tester, gps: gps);
      expect(connector.received, [(28.0641, -82.4133)]);
      connector.dispose();
    });

    testWidgets('$radio hears every 10 minutes from a phone that stays put', (
      tester,
    ) async {
      final connector = await connect(tester, gps: gps);
      await tester.pump(minutes5);
      expect(connector.received, hasLength(1));
      await tester.pump(minutes5);
      expect(connector.received, hasLength(2));
      await tester.pump(minutes5);
      expect(connector.received, hasLength(2));
      phone.latitude = 28.0741;
      await tester.pump(minutes5);
      expect(connector.received.last, (28.0741, -82.4133));
      phone.latitude = 28.0841;
      await tester.pump(minutes5);
      expect(connector.received.last, (28.0841, -82.4133));
      expect(connector.received, hasLength(4));
      connector.dispose();
    });

    testWidgets('$radio gets it again right after Revert', (tester) async {
      final connector = await connect(tester, gps: gps);
      await connector.setNodeLocation(lat: 29, lon: -81);
      await tester.pump(minutes5);
      expect(connector.received.last, (29.0, -81.0));
      await connector.revertManualLocation();
      await tester.pump(const Duration(seconds: 1));
      expect(connector.received.last, (28.0641, -82.4133));
      connector.dispose();
    });
  }

  testWidgets('a radio with a GPS fix keeps showing its own position', (
    tester,
  ) async {
    final connector = _Connector(gps: true)..fix = (28.05, -82.4);
    await connector.plugIn();
    await tester.pump(const Duration(seconds: 1));
    expect(connector.received, hasLength(1));
    expect(connector.selfLatitude, 28.05);
    connector.reportSelf();
    expect(connector.selfLatitude, 28.05);
    expect(connector.radioHasPhoneLocation, isFalse);
    final map = MapLocationService(connector)..start();
    await tester.pump(const Duration(seconds: 1));
    expect(map.source, MapLocationSource.radio);
    expect(map.position, const LatLng(28.05, -82.4));
    map.dispose();
    connector.dispose();
  });

  for (final gps in [false, true]) {
    final radio = 'a radio with${gps ? ' GPS but no signal' : 'out GPS'}';

    testWidgets('with $radio, the app uses the phone and not its echo', (
      tester,
    ) async {
      final connector = await connect(tester, gps: gps);
      connector.reportSelf();
      expect(connector.selfLatitude, 28.0641);
      expect(connector.radioHasPhoneLocation, isTrue);

      phone.latitude = 28.0642; // Walked on; the radio has not heard yet.
      final shared = await LocationSharingService.getCurrentCoordinates(
        connector,
      );
      expect(shared.latitude, 28.0642);
      final map = MapLocationService(connector)..start();
      await tester.pump(const Duration(seconds: 1));
      expect(map.source, MapLocationSource.phone);
      expect(map.position, const LatLng(28.0642, -82.4133));

      // Walk for 21 minutes, a step every 10 seconds. The map keeps up, and
      // never jumps back to what the radio was told earlier.
      phone.lookupTime = const Duration(seconds: 4);
      for (var step = 0; step < 126; step++) {
        phone.latitude += 0.0001;
        phone.updates.add(phone.at(DateTime.now()));
        await tester.pump(const Duration(seconds: 10));
        expect(map.source, MapLocationSource.phone, reason: 'step $step');
        expect(map.position!.latitude, phone.latitude, reason: 'step $step');
      }
      expect(connector.received.length, inInclusiveRange(5, 6));
      map.dispose();
      connector.dispose();
    });

    testWidgets('with $radio, a phone that gets lost stays on the map', (
      tester,
    ) async {
      final connector = await connect(tester, gps: gps);
      connector.reportSelf();
      phone.lost = true;
      final map = MapLocationService(connector)..start();
      await tester.pump(const Duration(seconds: 1));
      expect(map.source, MapLocationSource.phone);
      expect(map.position, const LatLng(28.0641, -82.4133));
      map.dispose();
      connector.dispose();
    });
  }

  testWidgets('a GPS signal takes over from the phone on the map', (
    tester,
  ) async {
    final connector = await connect(tester, gps: true);
    connector.reportSelf();
    final map = MapLocationService(connector)..start();
    await tester.pump(const Duration(seconds: 1));
    expect(map.source, MapLocationSource.phone);

    connector
      ..fix = (28.05, -82.4)
      ..reportSelf();
    await tester.pump(const Duration(seconds: 1));
    expect(map.source, MapLocationSource.radio);
    expect(map.position, const LatLng(28.05, -82.4));
    map.dispose();
    connector.dispose();
  });

  testWidgets('a lost phone does not pass off an old position as current', (
    tester,
  ) async {
    // Tests run on a computer, which may use a position up to 30 minutes old.
    phone
      ..lost = true
      ..lastKnown = phone.at(DateTime.now().subtract(minutes5 * 7));
    final connector = await connect(tester, gps: false);
    expect(connector.received, isEmpty);
    phone.lastKnown = phone.at(DateTime.now().subtract(minutes5));
    await tester.pump(minutes5);
    expect(connector.received, hasLength(1));
    connector.dispose();
  });
}
