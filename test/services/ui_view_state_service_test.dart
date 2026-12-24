import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/services/ui_view_state_service.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ChannelSortOption> _sortAfterStart(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  PrefsManager.reset();
  await PrefsManager.initialize();
  final service = UiViewStateService();
  await service.initialize();
  return service.channelsSortOption;
}

void main() {
  test('channels start with the latest message on top', () async {
    expect(await _sortAfterStart({}), ChannelSortOption.latestMessages);
  });

  test('a sort that was picked stays', () async {
    for (final option in ChannelSortOption.values) {
      expect(
        await _sortAfterStart({'ui_channels_sort_option': option.name}),
        option,
      );
    }
  });

  test('a sort picked in an old version stays', () async {
    for (final option in ChannelSortOption.values) {
      expect(
        await _sortAfterStart({'ui_channels_sort_index': option.index}),
        option,
      );
    }
  });

  test('channels dragged into an order stay that way', () async {
    expect(
      await _sortAfterStart({'channel_order_0123456789': '[2,0,1]'}),
      ChannelSortOption.manual,
    );
    expect(
      await _sortAfterStart({
        'channel_order_0123456789': '[2,0,1]',
        'ui_channels_sort_option': 'latestMessages',
      }),
      ChannelSortOption.latestMessages,
    );
  });

  test('picking another sort is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
    final service = UiViewStateService();
    await service.initialize();
    service.setChannelsSortOption(ChannelSortOption.manual);
    await Future<void>.delayed(Duration.zero);

    final afterRestart = UiViewStateService();
    await afterRestart.initialize();
    expect(afterRestart.channelsSortOption, ChannelSortOption.manual);
  });
}
