import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/l10n/app_localizations.dart';
import 'package:meshusf/screens/settings_screen.dart';
import 'package:meshusf/services/app_settings_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Connector extends MeshCoreConnector {
  final setByHand = <(double, double)>[];

  @override
  bool get isConnected => true;
  @override
  double get selfLatitude => 28.0641;
  @override
  double get selfLongitude => -82.4133;
  @override
  Map<String, String> get currentCustomVars => {
    'gps': '1',
    'gps_interval': '900',
  };
  @override
  Future<void> setNodeLocation({
    required double lat,
    required double lon,
  }) async => setByHand.add((lat, lon));
  @override
  Future<void> sendFrame(
    Uint8List data, {
    String? channelSendQueueId,
    bool expectsGenericAck = false,
    bool waitForGenericAck = false,
  }) async {}
  @override
  Future<void> refreshDeviceInfo() async {}
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
    PackageInfo.setMockInitialValues(
      appName: 'MeshUSF',
      packageName: 'test',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  // The screen keeps a spinner turning while the radio has not described
  // itself, so it never settles.
  Future<void> wait(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<_Connector> openDialog(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final connector = _Connector();
    addTearDown(connector.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MeshCoreConnector>.value(value: connector),
          ChangeNotifierProvider(create: (_) => AppSettingsService()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );
    await wait(tester);
    await tester.tap(find.text('Location'));
    await wait(tester);
    expect(find.text('28.064100'), findsOneWidget);
    return connector;
  }

  testWidgets('saving a GPS interval does not set the location by hand', (
    tester,
  ) async {
    final connector = await openDialog(tester);
    await tester.enterText(find.widgetWithText(TextField, '900'), '600');
    await tester.tap(find.text('Save'));
    await wait(tester);
    expect(connector.setByHand, isEmpty);
  });

  testWidgets('saving other coordinates does', (tester) async {
    final connector = await openDialog(tester);
    await tester.enterText(find.widgetWithText(TextField, '28.064100'), '29');
    await tester.tap(find.text('Save'));
    await wait(tester);
    expect(connector.setByHand, [(29.0, -82.4133)]);
  });
}
