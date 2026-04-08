import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';

class ApiLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      errorMethodCount: 8,
      lineLength: 120,
      colors: true,
      printEmojis: true,
      printTime: true,
    ),
  );

  static final DateFormat _timeFormat = DateFormat('HH:mm:ss.SSS');

  static void logRequest({
    required String requestId,
    required String method,
    required String url,
    required Map<String, dynamic> headers,
    dynamic body,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;

    final timestamp = _timeFormat.format(DateTime.now());
    final logEntry = '''
→ REQUEST [$requestId] at $timestamp
┌ Method: $method
├ URL: $url
├ Headers: $headers
└ Body: $body
''';

    _logger.i(logEntry); // Fixed: Remove extra arguments
  }

  static void logResponse({
    required String requestId,
    required int? statusCode,
    required Duration duration,
    required Map<String, dynamic> headers,
    dynamic body,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;

    final timestamp = _timeFormat.format(DateTime.now());
    final logEntry = '''
← RESPONSE [$requestId] at $timestamp
┌ Status: $statusCode
├ Duration: ${duration.inMilliseconds}ms
├ Headers: $headers
└ Body: $body
''';

    _logger.i(logEntry); // Fixed: Remove extra arguments
  }

  static void logError({
    required String requestId,
    required String message,
    required dynamic error,
    StackTrace? stackTrace,
    Map<String, dynamic>? context,
  }) {
    if (!kDebugMode) return;

    final timestamp = _timeFormat.format(DateTime.now());
    final logEntry = '''
⚠ ERROR [$requestId] at $timestamp
┌ Message: $message
├ Error: $error
├ Context: $context
└ Stack Trace:
$stackTrace
''';

    _logger.e(logEntry); // Fixed: Remove extra arguments
  }

  static void debug(String message, [dynamic data]) {
    if (!kDebugMode) return;
    _logger.d('🔍 $message${data != null ? '\n$data' : ''}');
  }

  static void info(String message, [dynamic data]) {
    if (!kDebugMode) return;
    _logger.i('ℹ️ $message${data != null ? '\n$data' : ''}');
  }

  static void warning(String message, [dynamic data]) {
    if (!kDebugMode) return;
    _logger.w('⚠️ $message${data != null ? '\n$data' : ''}');
  }
}
