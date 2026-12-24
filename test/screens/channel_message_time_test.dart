import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/l10n/app_localizations.dart';
import 'package:meshusf/models/channel.dart';
import 'package:meshusf/models/channel_message.dart';
import 'package:meshusf/models/contact.dart';
import 'package:meshusf/screens/channel_chat_screen.dart';
import 'package:meshusf/screens/channel_message_path_screen.dart';
import 'package:meshusf/services/app_settings_service.dart';
import 'package:meshusf/services/chat_text_scale_service.dart';
import 'package:meshusf/services/path_history_service.dart';
import 'package:meshusf/services/storage_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Connector extends MeshCoreConnector {
  final messages = <ChannelMessage>[];

  @override
  bool get isConnected => true;
  @override
  String? get selfName => 'Sam';
  @override
  List<Contact> get allContactsUnfiltered => const [];
  @override
  List<ChannelMessage> getChannelMessages(Channel channel) => messages;
  @override
  void acquireRadioStatsPolling() {}
  @override
  void releaseRadioStatsPolling() {}
  @override
  void setActiveChannel(int? index) {}
}

void main() {
  late _Connector connector;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
    connector = _Connector();
  });
  tearDown(() => connector.dispose());

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MeshCoreConnector>.value(value: connector),
          ChangeNotifierProvider(create: (_) => AppSettingsService()),
          ChangeNotifierProvider(create: (_) => ChatTextScaleService()),
          ChangeNotifierProvider(
            create: (_) => PathHistoryService(StorageService()),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final today = DateUtils.dateOnly(DateTime.now());
  final wrongClock = ChannelMessage(
    senderName: 'Bo',
    text: 'Need water',
    timestamp: today.subtract(const Duration(days: 5, hours: -9)),
    correctedTime: today.add(const Duration(minutes: 32)),
    isArrivalTime: true,
    isOutgoing: false,
    channelIndex: 1,
  );

  testWidgets('a message from a wrong clock is shown last, under today', (
    tester,
  ) async {
    connector.messages.addAll([
      ChannelMessage(
        senderName: 'Al',
        text: 'Setting up',
        timestamp: today.add(const Duration(minutes: 10)),
        isOutgoing: false,
        channelIndex: 1,
      ),
      wrongClock,
    ]);
    await show(
      tester,
      ChannelChatScreen(
        channel: Channel(index: 1, name: 'USF CERT', psk: Uint8List(16)),
      ),
    );

    expect(find.text('Today'), findsOneWidget);
    expect(find.textContaining(RegExp('^12:10')), findsOneWidget);
    expect(find.textContaining(RegExp('^Received 12:32')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Need water')).dy,
      greaterThan(tester.getTopLeft(find.text('Setting up')).dy),
    );
  });

  testWidgets('its details say that the sender\'s clock is wrong', (
    tester,
  ) async {
    await show(tester, ChannelMessagePathScreen(message: wrongClock));
    expect(find.text('Received 0:32'), findsOneWidget);
    expect(find.text('SENDER\'S CLOCK'), findsOneWidget);
    expect(find.textContaining('09:00 (wrong)'), findsOneWidget);
  });
}
