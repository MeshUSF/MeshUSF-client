import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/l10n/app_localizations.dart';
import 'package:meshusf/models/channel.dart';
import 'package:meshusf/models/channel_message.dart';
import 'package:meshusf/screens/channels_screen.dart';
import 'package:meshusf/services/app_settings_service.dart';
import 'package:meshusf/services/ui_view_state_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:meshusf/theme/mesh_theme.dart';
import 'package:meshusf/widgets/mesh_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Connector extends MeshCoreConnector {
  final messages = <int, List<ChannelMessage>>{};

  @override
  bool get isConnected => true;
  @override
  MeshCoreConnectionState get state => MeshCoreConnectionState.connected;
  @override
  List<Channel> get channels => [
    for (final (index, name) in ['Public', 'Logistics', 'Shelters'].indexed)
      Channel(index: index, name: name, psk: Uint8List(16)..[0] = index + 1),
  ];
  @override
  Future<void> getChannels({int? maxChannels, bool force = false}) async {}
  @override
  List<ChannelMessage> getChannelMessages(Channel channel) =>
      messages[channel.index] ?? [];

  void receive(int channelIndex, {required Duration ago}) {
    (messages[channelIndex] ??= []).add(
      ChannelMessage(
        senderName: 'Ana',
        text: 'Hello',
        timestamp: DateTime.now().subtract(ago),
        isOutgoing: false,
        channelIndex: channelIndex,
      ),
    );
    notifyListeners();
  }
}

Future<_Connector> _show(
  WidgetTester tester, {
  Map<String, Object> saved = const {},
}) async {
  SharedPreferences.setMockInitialValues(saved);
  PrefsManager.reset();
  await PrefsManager.initialize();
  final viewState = UiViewStateService();
  await viewState.initialize();
  final connector = _Connector()
    ..receive(0, ago: const Duration(days: 3))
    ..receive(1, ago: const Duration(minutes: 5));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<MeshCoreConnector>.value(value: connector),
        ChangeNotifierProvider(create: (_) => AppSettingsService()),
        ChangeNotifierProvider.value(value: viewState),
      ],
      child: MaterialApp(
        theme: MeshTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ChannelsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return connector;
}

List<String> _names(WidgetTester tester) {
  final names = ['Public', 'Logistics', 'Shelters'];
  double top(String name) => tester.getTopLeft(find.text(name)).dy;
  return names..sort((a, b) => top(a).compareTo(top(b)));
}

void main() {
  testWidgets('the channel with the newest message is on top', (tester) async {
    final connector = await _show(tester);
    expect(_names(tester), ['Logistics', 'Public', 'Shelters']);

    connector.receive(2, ago: Duration.zero);
    await tester.pump(
      const Duration(milliseconds: 100),
    ); // It tells in batches.
    expect(_names(tester), ['Shelters', 'Logistics', 'Public']);
    // The rows change places without fading in again.
    for (final fade in tester.widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(ListEntrance),
        matching: find.byType(FadeTransition),
      ),
    )) {
      expect(fade.opacity.value, 1);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('channels dragged into an order stay that way', (tester) async {
    final connector = await _show(
      tester,
      saved: {'channel_order_0123456789': '[0,1,2]'},
    );
    connector.receive(2, ago: Duration.zero);
    await tester.pumpAndSettle();
    expect(_names(tester), ['Public', 'Logistics', 'Shelters']);
  });
}
