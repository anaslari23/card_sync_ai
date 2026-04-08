import 'dart:convert';
import 'dart:io';

import 'package:card_sync_ai/constants/app_constant.dart';
import 'package:card_sync_ai/managers/odoo_rpc_api_manager.dart';
import 'package:card_sync_ai/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

import '../exports.dart';

enum RequestType {
  get,
  post,
  put,
  delete,
  patch,
  head,
}

class ApiManager {
  static const bool showLogGlobal = true;

  /// Get the dynamic base URL from stored credentials or use default
  static String get baseUrl {
    try {
      final credentials = Get.find<AuthService>().loginCredentials.value;
      if (credentials != null && credentials.baseUrl.isNotEmpty) {
        return credentials.fullApiBaseUrl;
      }
    } catch (e) {
      // AuthService not initialized yet, use default
    }
    return AppConstant.apiBaseUrl;
  }

  /// Track the last API request time per endpoint to prevent flooding
  static final Map<String, DateTime> _lastRequestTimes = {};

  /// Minimum time between identical requests (milliseconds)
  static const int _minRequestInterval = 100;

  /// Checks if a request to the same endpoint is being made too quickly
  static bool _shouldThrottleRequest(String endpoint) {
    final now = DateTime.now();
    final lastTime = _lastRequestTimes[endpoint];

    if (lastTime != null) {
      final timeSinceLastRequest = now.difference(lastTime).inMilliseconds;
      if (timeSinceLastRequest < _minRequestInterval) {
        print("Throttling request to $endpoint - too many requests");
        return true;
      }
    }

    _lastRequestTimes[endpoint] = now;
    return false;
  }

  static Future<ApiResponse> request({
    required RequestType type,
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
    Map<String, String> parameters = const <String, String>{},
    bool showAlert = true,
    bool showLoader = true,
    String? database, // Add database parameter
  }) async {
    final logger = Logger();
    if (showLoader) {
      // LoadingManager.startLoading();
    }

    try {
      final DateTime startTime = DateTime.now();
      final String requestId = Uuid().v1();
      final String requestUrl = isFullUrl ? endPoint : "$baseUrl$endPoint";
      final parsedRequestUrl = Uri.parse(requestUrl);
      final jsonBody = jsonEncode(data);

      // Prevent too many requests to the same endpoint
      if (_shouldThrottleRequest(endPoint)) {
        // Return cached response if available or throw error
        // For now, we'll just delay the request
        await Future.delayed(Duration(milliseconds: _minRequestInterval));
      }

      // Log request details
      if (showLog) {
        Map<String, dynamic> m = <String, dynamic>{
          "REQUEST ID": requestId,
          "DATE TIME": DateFormat().format(startTime),
          "METHOD": type.name,
          "URL": requestUrl,
          "HEADERS": headers(
              database:
                  database), // Pass database to show correct headers in log
          "BODY": jsonBody,
        };

        logger.e(m);
      }

      late http.Response rawResponse;

      // Make the request based on the type
      if (type == RequestType.get) {
        rawResponse = await http.get(
          parsedRequestUrl,
          headers: headers(database: database),
        );
      } else if (type == RequestType.post) {
        rawResponse = await http.post(
          parsedRequestUrl,
          headers: headers(database: database),
          body: jsonBody,
        );
      } else if (type == RequestType.put) {
        rawResponse = await http.put(
          parsedRequestUrl,
          headers: headers(database: database),
          body: jsonBody,
        );
      } else if (type == RequestType.delete) {
        rawResponse = await http.delete(
          parsedRequestUrl,
          headers: headers(database: database),
          body: jsonBody,
        );
      } else if (type == RequestType.patch) {
        rawResponse = await http.patch(
          parsedRequestUrl,
          headers: headers(database: database),
          body: jsonBody,
        );
      } else if (type == RequestType.head) {
        rawResponse = await http.head(
          parsedRequestUrl,
          headers: headers(database: database),
        );
      }

      final DateTime endTime = DateTime.now();
      final Duration duration = endTime.difference(startTime);

      final apiResponse = ApiResponse(
        rawResponse: rawResponse,
        requestId: requestId,
      );

      // Log response details
      if (showLog) {
        Map<String, dynamic> m = <String, dynamic>{
          "RESPONSE ID": requestId,
          "DATE TIME": DateFormat().format(endTime),
          "STATUS CODE": apiResponse.rawResponse?.statusCode ?? -1,
          "DURATION": "${duration.inMilliseconds} Milliseconds",
          "HEADERS": apiResponse.rawResponse?.headers ?? {},
          "BODY": apiResponse.body,
        };

        logger.e(m);
      }

      // Handle API-level error responses, even if HTTP status is 200
      if (apiResponse.isNotSuccess &&
          showAlert &&
          apiResponse.message.trim().isNotEmpty) {
        // showToast(apiResponse.message, isError: true);
      } else if (showAlert && apiResponse.message.trim().isNotEmpty) {
        // showToast(apiResponse.message, isSuccess: true);
      }

      return apiResponse;
    } catch (e) {
      logger.e("API REQUEST FAILED", error: e);
      if (showAlert) {
        // Categorize errors and show appropriate messages
        if (e is http.ClientException) {
          // showToast("Network error. Please check your connection", isError: true);
        } else if (e is FormatException) {
          // showToast("Invalid response format", isError: true);
        } else {
          // showToast("Something went wrong. Please try again", isError: true);
        }
      }
      // Return a standardized error response
      return ApiResponse.error(e.toString());
    } finally {
      if (showLoader) {
        // LoadingManager.dismissLoading();
      }
    }
  }

  static Future<ApiResponse> getRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
  }) {
    return ApiManager.request(
      type: RequestType.get,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
    );
  }

  static Future<ApiResponse> postRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
    String? database, // Add database parameter
  }) async {
    return ApiManager.request(
      type: RequestType.post,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
      database: database, // Pass database parameter
    );
  }

  static Future<ApiResponse> putRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
  }) {
    return ApiManager.request(
      type: RequestType.put,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
    );
  }

  static Future<ApiResponse> patchRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
  }) {
    return ApiManager.request(
      type: RequestType.patch,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
    );
  }

  static Future<ApiResponse> deleteRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
  }) {
    return ApiManager.request(
      type: RequestType.delete,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
    );
  }

  static Future<ApiResponse> headRequest({
    Map<String, dynamic>? data = const <String, dynamic>{},
    required String endPoint,
    bool isFullUrl = false,
    bool showLog = showLogGlobal,
  }) {
    return ApiManager.request(
      type: RequestType.head,
      data: data,
      endPoint: endPoint,
      isFullUrl: isFullUrl,
      showLog: showLog,
    );
  }

  static Map<String, String> headers({String? database}) {
    // Get database name from parameter or credentials
    String? db = database;
    if (db == null) {
      try {
        db = Get.find<AuthService>().loginCredentials.value?.db;
      } catch (e) {
        // AuthService not initialized yet
      }
    }

    final Map<String, String> baseHeaders = {
      "Content-type": "application/json",
      "Accept": "application/json",
      "Access-Control-Allow-Origin": "*",
      // "clientuserid": "${getClientId()}",
      // "deviceid": getDeviceId() ?? "",
      // "Token": Get.find<AuthService>().loginCredentials.value?.token ?? "",
      "Authorization":
          "Bearer ${Get.find<AuthService>().loginCredentials.value?.token ?? ""}",
      // "Cookie": "session=${OdooRpcApiManager.currentSessionId}",
      // "Cookie": "session_id=${OdooRpcApiManager.currentSessionId}",
      "Cookie":
          "session=${OdooRpcApiManager.currentSessionId}; session_id=${OdooRpcApiManager.currentSessionId}",
    };

    // Add X-Odoo-Database header with selected database
    if (db != null && db.isNotEmpty) {
      baseHeaders[AppConstant.header] = db;
      if (showLogGlobal) {
        print("✓ X-Odoo-Database header added: $db");
      }
    } else {
      if (showLogGlobal) {
        print(
            "⚠ Warning: X-Odoo-Database header not set (database is null or empty)");
      }
    }

    return baseHeaders;
  }
}

class ApiResponse<T> {
  final String requestId;
  final http.Response? rawResponse;
  final String? errorMessage;
  final bool isNetworkError;

  ApiResponse({
    required this.rawResponse,
    required this.requestId,
    this.errorMessage,
    this.isNetworkError = false,
  });

  // Factory constructor for error responses without a rawResponse
  factory ApiResponse.error(String errorMsg) {
    return ApiResponse(
      rawResponse: null,
      requestId: Uuid().v1(),
      errorMessage: errorMsg,
      isNetworkError: true,
    );
  }

  dynamic get body {
    if (rawResponse == null) {
      return {"status": "error", "message": errorMessage};
    }

    dynamic r;
    try {
      r = jsonDecode(rawResponse!.body);
    } catch (e) {
      print("""
        
      ---------- RESPONSE ----------
      
      ID: $requestId      
      RAW RESPONSE BODY: ${rawResponse!.body}
      PARSE ERROR: $e

      ---------- RESPONSE ----------
      
      """);
      // Return a standardized format even when parsing fails
      r = {
        "status": "error",
        "message": "Invalid response format",
        "rawBody": rawResponse!.body
      };
    }
    return r;
  }

  bool get isSuccess {
    if (isNetworkError || rawResponse == null) return false;
    return body['status'] == 'success' ||
        body['status'] == 'ok' ||
        body['status'] == '1' ||
        body['status'] == 1;
  }

  bool get isNotSuccess => !isSuccess;

  String get message => "${body['message'] ?? ""}";

  dynamic get data => body['data'];

  int get statusCode => rawResponse?.statusCode ?? -1;

  bool get isServerError => statusCode >= 500;
  bool get isClientError => statusCode >= 400 && statusCode < 500;
  bool get isAuthError => statusCode == 401 || statusCode == 403;

  withG<T>() {}
}

class ApiErrorHandler {
  static void handleError(dynamic error, {bool showToast = true}) {
    if (error is ApiResponse) {
      _handleApiResponse(error, showToast: showToast);
    } else if (error is SocketException) {
      _handleNetworkError(showToast);
    } else if (error is http.ClientException) {
      _handleHttpClientError(error, showToast);
    } else if (error is FormatException) {
      _handleFormatException(error, showToast);
    } else {
      _handleGenericError(error, showToast);
    }
  }

  static void _handleApiResponse(ApiResponse response,
      {bool showToast = true}) {
    if (response.isAuthError) {
      _handleAuthError(showToast);
      return;
    }

    if (response.isServerError) {
      if (showToast) {
        // showToast("Server error. Please try again later.", isError: true);
      }
    } else if (!response.isSuccess && showToast) {
      // showToast(response.message.isNotEmpty
      //     ? response.message
      //     : "Request failed. Please try again.", isError: true);
    }
  }

  static void _handleAuthError(bool showToast) {
    // Handle authentication issues (token expired, etc)
    if (showToast) {
      // showToast("Your session has expired. Please log in again.", isError: true);
    }

    // Clear auth data and navigate to login
    // Get.find<AuthService>().logout();
    // Get.offAllNamed(Routes.LOGIN);
  }

  static void _handleNetworkError(bool showToast) {
    if (showToast) {
      // showToast("No internet connection. Please check your network.", isError: true);
    }
  }

  static void _handleHttpClientError(
      http.ClientException error, bool showToast) {
    if (showToast) {
      // showToast("Connection error. Please try again.", isError: true);
    }
  }

  static void _handleFormatException(FormatException error, bool showToast) {
    if (showToast) {
      // showToast("Data format error. Please contact support.", isError: true);
    }
  }

  static void _handleGenericError(dynamic error, bool showToast) {
    if (showToast) {
      // showToast("An unexpected error occurred. Please try again.", isError: true);
    }
  }
}
