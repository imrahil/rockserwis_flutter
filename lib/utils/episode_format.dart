import 'package:intl/intl.dart';
import 'package:rockserwis_podcaster/models/episode.dart';

/// How an episode's date, length and progress are shown in the UI.
extension EpisodeFormat on Episode {
  bool get isStarted => progress > 0 && total > 0;

  /// The last seconds are usually a jingle: count them as finished.
  bool get isFinished => isStarted && progressFraction >= 0.97;

  /// Whether it was played since the history was last cleared, which resets
  /// [updatedAt] to the date that new episodes have.
  bool get isInHistory => updatedAt?.isAfter(DateTime.utc(2000, 1, 2)) ?? false;

  double get progressFraction =>
      total > 0 ? (progress / total).clamp(0.0, 1.0) : 0;

  /// "22 Sep", with the year when it isn't the current one.
  String get shortDate => DateFormat(
    date.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy',
  ).format(date);

  /// For example "Sunday, 22 September 2024".
  String get longDate => DateFormat('EEEE, d MMMM yyyy').format(date);

  /// "58 min", "6 h 37 min", or null when the length is unknown.
  String? get lengthLabel => episodeDuration > 0
      ? formatLength(Duration(seconds: episodeDuration.round()))
      : null;

  /// "32 min left", "Played", or the length when it hasn't been started.
  String? get statusLabel {
    if (isFinished) return 'Played';
    if (isStarted) {
      return '${formatLength(Duration(milliseconds: total - progress))} left';
    }
    return lengthLabel;
  }
}

String formatLength(Duration length) {
  final minutes = (length.inSeconds / 60).ceil();
  if (minutes < 60) return '$minutes min';

  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}
