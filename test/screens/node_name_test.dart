import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/l10n/app_localizations.dart';
import 'package:meshusf/screens/settings_screen.dart';
import 'package:meshusf/services/app_settings_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

class _Connector extends MeshCoreConnector {
  final names = <String>[];

  @override
  MeshCoreConnectionState get state => MeshCoreConnectionState.connected;

  @override
  bool get isConnected => true;

  @override
  String? get selfName => '[CERT] Sam';

  @override
  Future<void> setNodeName(String name) async => names.add(name);

  @override
  Future<void> refreshDeviceInfo() async {}
}

void main() {
  testWidgets('a name that other apps cannot read is refused', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    PackageInfo.setMockInitialValues(
      appName: 'MeshUSF',
      packageName: 'test',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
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
    await tester.pump();
    await tester.tap(find.text('Node Name'));
    await tester.pump(const Duration(seconds: 1));

    final save = find.widgetWithText(TextButton, 'Save');
    final refusal = find.text("A name can't contain : [ or ]");
    expect(refusal, findsOneWidget, reason: 'the present name has brackets');
    await tester.tap(save);
    await tester.pump(const Duration(seconds: 1));
    expect(connector.names, isEmpty);

    await tester.enterText(find.byType(TextField), 'CERT: Sam');
    await tester.pump(const Duration(seconds: 1));
    expect(refusal, findsOneWidget);

    await tester.enterText(find.byType(TextField), ' CERT Sam ');
    await tester.pump(const Duration(seconds: 1));
    expect(refusal, findsNothing);
    await tester.tap(save);
    await tester.pump(const Duration(seconds: 1));
    expect(connector.names, ['CERT Sam']);
  });
}
