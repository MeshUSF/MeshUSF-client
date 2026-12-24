import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/l10n/app_localizations.dart';
import 'package:meshusf/models/app_settings.dart';
import 'package:meshusf/models/channel.dart';
import 'package:meshusf/models/channel_message.dart';
import 'package:meshusf/models/contact.dart';
import 'package:meshusf/models/message.dart';
import 'package:meshusf/screens/channel_chat_screen.dart';
import 'package:meshusf/screens/chat_screen.dart';
import 'package:meshusf/screens/map_screen.dart';
import 'package:meshusf/services/app_settings_service.dart';
import 'package:meshusf/services/chat_text_scale_service.dart';
import 'package:meshusf/services/map_tile_cache_service.dart';
import 'package:meshusf/services/path_history_service.dart';
import 'package:meshusf/services/storage_service.dart';
import 'package:meshusf/services/translation_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:meshusf/theme/mesh_theme.dart';
import 'package:meshusf/widgets/location_share_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Settings extends AppSettingsService {
  @override
  final settings = AppSettings(imageMessagesEnabled: false);
}

class _Tiles extends ChangeNotifier implements MapTileCacheService {
  @override
  Widget buildTileLayer(BuildContext context, {double opacity = 1}) =>
      const SizedBox.shrink();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _channel = Channel(index: 1, name: 'USF CERT', psk: Uint8List(16));
final _contact = Contact(
  publicKey: Uint8List(32),
  name: 'Alex',
  type: 1,
  pathLength: -1,
  path: Uint8List(0),
  lastSeen: DateTime(2026, 12, 22),
);

final _repeater = Contact(
  publicKey: Uint8List(32)..[0] = 1,
  name: 'Library roof',
  type: 2,
  pathLength: 0,
  path: Uint8List(0),
  latitude: 28.0570,
  longitude: -82.4122,
  lastSeen: DateTime.now(),
);

class _Connector extends MeshCoreConnector {
  final posts = <ChannelMessage>[];
  final direct = <Message>[];

  void post(String sender, String text, {required int minute}) {
    posts.add(
      ChannelMessage(
        senderName: sender,
        text: text,
        timestamp: DateTime(2026, 12, 22, 10, minute),
        isOutgoing: sender == selfName,
        status: ChannelMessageStatus.sent,
        channelIndex: 1,
      ),
    );
    notifyListeners();
  }

  @override
  bool get isConnected => true;
  @override
  String get selfName => 'Me';
  @override
  double get selfLatitude => 28.0600;
  @override
  double get selfLongitude => -82.4100;
  @override
  List<Contact> get allContacts => [_repeater];
  @override
  List<Channel> get channels => [_channel];
  @override
  List<ChannelMessage> getChannelMessages(Channel channel) => posts;
  @override
  List<Message> getMessages(Contact contact) => direct;
  @override
  Future<void> getChannels({int? maxChannels, bool force = false}) async {}
  @override
  Future<void> sendFrame(
    Uint8List data, {
    String? channelSendQueueId,
    bool expectsGenericAck = false,
    bool waitForGenericAck = false,
  }) async {}
  @override
  void acquireRadioStatsPolling() {}
  @override
  void releaseRadioStatsPolling() {}
  @override
  void setActiveChannel(int? channelIndex) {}
  @override
  void setActiveContact(String? contactKeyHex) {}
}

void main() {
  late _Connector connector;

  setUpAll(() async {
    for (final font in {
      'Inter': 'assets/fonts/Inter.ttf',
      'JetBrains Mono': 'assets/fonts/JetBrainsMono.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
    connector = _Connector();
  });
  tearDown(() => connector.dispose());

  Future<void> show(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MeshCoreConnector>.value(value: connector),
          ChangeNotifierProvider<AppSettingsService>(
            create: (_) => _Settings(),
          ),
          ChangeNotifierProvider(
            create: (_) => PathHistoryService(StorageService()),
          ),
          ChangeNotifierProvider(create: (_) => ChatTextScaleService()),
          ChangeNotifierProvider<MapTileCacheService>(create: (_) => _Tiles()),
          ChangeNotifierProvider(
            create: (context) =>
                TranslationService(context.read<AppSettingsService>()),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MeshTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!autoUpdateGoldenFiles) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/$name.png'),
    );
  }

  Finder text(String text) => find.text(text, findRichText: true);

  Future<void> openOnMap(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    // The chat waits to see if this is the first half of a double tap.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
  }

  LatLng flag(WidgetTester tester) => tester
      .widgetList<MarkerLayer>(find.byType(MarkerLayer))
      .expand((layer) => layer.markers)
      .singleWhere(
        (marker) =>
            marker.child is GestureDetector &&
            find
                .descendant(
                  of: find.byWidget(marker.child),
                  matching: find.byIcon(Icons.flag),
                )
                .evaluate()
                .isNotEmpty,
      )
      .point;

  testWidgets('a location from a radio is a button that opens the map', (
    tester,
  ) async {
    connector
      ..post('Ana', 'Where is everyone?', minute: 30)
      ..post('Sam', 'POS 28.05870,-82.41390 (GPS, 12m ago)', minute: 32)
      ..post('Me', 'POS 28.06120,-82.41050', minute: 33);
    await show(tester, ChannelChatScreen(channel: _channel));
    expect(find.byType(LocationShareButton), findsNWidgets(2));
    expect(text('28.058700, -82.413900'), findsOneWidget);
    expect(text('GPS, 12m ago'), findsOneWidget);
    expect(find.textContaining('POS', findRichText: true), findsNothing);
    await capture(tester, 'radio-location-message');

    Finder card(String text) => find.widgetWithText(LocationShareButton, text);
    await openOnMap(tester, card('GPS, 12m ago'));
    final map = tester.widget<MapScreen>(find.byType(MapScreen));
    expect(map.highlightPosition, const LatLng(28.0587, -82.4139));
    expect(map.highlightLabel, 'Sam');
    // The pin marks the one that was opened, and the flag the other radio.
    expect(find.byIcon(Icons.location_on), findsOneWidget);
    expect(flag(tester), const LatLng(28.0612, -82.4105));
    expect(find.text('Sam'), findsOneWidget);
    await capture(tester, 'radio-location-map');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(LocationShareButton), findsNWidgets(2));

    await openOnMap(tester, card('28.061200, -82.410500'));
    expect(
      tester.widget<MapScreen>(find.byType(MapScreen)).highlightLabel,
      'Me',
    );
  });

  testWidgets('a direct message works the same', (tester) async {
    connector.direct.add(
      Message(
        senderKey: Uint8List(32),
        text: 'POS 28.05870,-82.41390 (saved, may be old)',
        timestamp: DateTime(2026, 12, 22, 10, 30),
        isOutgoing: false,
        status: MessageStatus.sent,
      ),
    );
    await show(tester, ChatScreen(contact: _contact));
    expect(text('Saved, may be old'), findsOneWidget);
    await openOnMap(tester, find.text('View on map'));
    final map = tester.widget<MapScreen>(find.byType(MapScreen));
    expect(map.highlightPosition, const LatLng(28.0587, -82.4139));
    expect(map.highlightLabel, 'Alex');
  });

  testWidgets('words around a location stay readable', (tester) async {
    connector.post('Sam', 'POS 28.05870,-82.41390 by the lake', minute: 1);
    await show(tester, ChannelChatScreen(channel: _channel));
    expect(text('POS 28.05870,-82.41390 by the lake'), findsOneWidget);
    expect(find.byType(LocationShareButton), findsNothing);
  });

  testWidgets('the map has one flag per radio, where it was last', (
    tester,
  ) async {
    connector
      ..post('Sam', 'POS 28.05870,-82.41390 (GPS)', minute: 10)
      ..post('Sam', 'POS 28.05900,-82.41300 (GPS, 3m ago)', minute: 20);
    await show(tester, const MapScreen());
    expect(flag(tester), const LatLng(28.059, -82.413));

    await tester.tap(find.byIcon(Icons.flag));
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsWidgets);
    expect(find.text('USF CERT'), findsOneWidget);
    expect(find.text('28.059000, -82.413000\nGPS, 3m ago'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('an earlier location opens where it was, not where it is now', (
    tester,
  ) async {
    connector
      ..post('Sam', 'POS 28.05870,-82.41390 (GPS)', minute: 10)
      ..post('Sam', 'POS 28.05900,-82.41300 (phone)', minute: 20);
    await show(tester, ChannelChatScreen(channel: _channel));
    await openOnMap(tester, find.widgetWithText(LocationShareButton, 'GPS'));
    expect(
      tester.widget<MapScreen>(find.byType(MapScreen)).highlightPosition,
      const LatLng(28.0587, -82.4139),
    );
    expect(find.byIcon(Icons.location_on), findsOneWidget);
    expect(flag(tester), const LatLng(28.059, -82.413));
  });

  testWidgets('names the flags once zoomed in', (tester) async {
    connector.post('Sam', 'POS 28.05870,-82.41390 (GPS)', minute: 10);
    await show(tester, const MapScreen());
    final camera = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    camera.move(const LatLng(28.0587, -82.4139), 13);
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsNothing);
    camera.move(const LatLng(28.0587, -82.4139), 16);
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
  });

  testWidgets('a removed flag comes back with the next location', (
    tester,
  ) async {
    connector.post('Sam', 'POS 28.05870,-82.41390 (GPS)', minute: 10);
    await show(tester, const MapScreen());
    await tester.tap(find.byIcon(Icons.flag));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.flag), findsNothing);

    // Still gone the next time the map opens.
    await tester.pumpWidget(const SizedBox.shrink());
    await show(tester, const MapScreen());
    expect(find.byIcon(Icons.flag), findsNothing);

    connector.post('Sam', 'POS 28.05900,-82.41300 (GPS)', minute: 40);
    await tester.pumpAndSettle();
    expect(flag(tester), const LatLng(28.059, -82.413));
  });

  testWidgets('opening a removed location from chat brings its flag back', (
    tester,
  ) async {
    connector.post('Sam', 'POS 28.05870,-82.41390 (GPS)', minute: 10);
    await show(tester, const MapScreen());
    await tester.tap(find.byIcon(Icons.flag));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await show(tester, ChannelChatScreen(channel: _channel));
    await openOnMap(tester, find.text('View on map'));
    await tester.pumpWidget(const SizedBox.shrink());
    await show(tester, const MapScreen());
    expect(find.byIcon(Icons.flag), findsOneWidget);
  });
}
