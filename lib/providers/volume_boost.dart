import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:rockserwis_podcaster/utils/const.dart';
import 'package:rockserwis_podcaster/utils/shared_preferences_provider.dart';

part 'volume_boost.g.dart';

/// How much louder than published episodes are played. Many are quieter than
/// what music apps such as Spotify play.
enum VolumeBoost {
  off('Off', 0),
  low('Low', 4),
  medium('Medium', 8),
  high('High', 12);

  const VolumeBoost(this.label, this.decibels);

  final String label;
  final double decibels;
}

@Riverpod(keepAlive: true)
class VolumeBoostNotifier extends _$VolumeBoostNotifier {
  @override
  VolumeBoost build() {
    final prefs = ref.watch(sharedPreferencesProvider).requireValue;
    final saved = prefs.getString(Const.volumeBoostKey);
    return VolumeBoost.values.asNameMap()[saved] ?? VolumeBoost.off;
  }

  Future<void> setBoost(VolumeBoost boost) async {
    final prefs = ref.read(sharedPreferencesProvider).requireValue;
    await prefs.setString(Const.volumeBoostKey, boost.name);
    state = boost;
  }
}
