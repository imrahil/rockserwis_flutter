import 'package:logger/logger.dart';
import 'package:rockserwis_podcaster/utils/diagnostics.dart';

/// Logs in release builds too, which the default filter doesn't, and also to
/// the [Diagnostics] file.
///
/// Keep the level at info: debug messages contain the login cookies.
final logger = Logger(
  level: Level.info,
  filter: ProductionFilter(),
  printer: SimplePrinter(colors: false),
  output: MultiOutput([ConsoleOutput(), _DiagnosticsOutput()]),
);

class _DiagnosticsOutput extends LogOutput {
  @override
  void output(OutputEvent event) =>
      Diagnostics.log('logger', event.lines.join('\n'));
}
