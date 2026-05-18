import 'package:flutter/foundation.dart';

enum ScanLogLevel { info, success, warn, error }

class ScanLogEntry {
  final DateTime time;
  final String tag;
  final String message;
  final ScanLogLevel level;

  ScanLogEntry({
    required this.tag,
    required this.message,
    required this.level,
  }) : time = DateTime.now();

  String get timestamp {
    final t = time;
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}:'
        '${t.second.toString().padLeft(2, '0')}.'
        '${(t.millisecond ~/ 10).toString().padLeft(2, '0')}';
  }
}

/// Singleton log buffer shared across the scan pipeline.
/// Clear at the start of each capture; read in the review screen.
class ScanLogger {
  ScanLogger._();
  static final ScanLogger instance = ScanLogger._();

  final ValueNotifier<List<ScanLogEntry>> entries =
      ValueNotifier(const []);

  void clear() => entries.value = const [];

  void info(String tag, String msg) =>
      _add(ScanLogEntry(tag: tag, message: msg, level: ScanLogLevel.info));

  void success(String tag, String msg) =>
      _add(ScanLogEntry(tag: tag, message: msg, level: ScanLogLevel.success));

  void warn(String tag, String msg) =>
      _add(ScanLogEntry(tag: tag, message: msg, level: ScanLogLevel.warn));

  void error(String tag, String msg) =>
      _add(ScanLogEntry(tag: tag, message: msg, level: ScanLogLevel.error));

  void _add(ScanLogEntry e) {
    debugPrint('[${e.tag}] ${e.message}');
    entries.value = [...entries.value, e];
  }
}
