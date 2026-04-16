import 'package:card_sync_ai/constants/app_constant.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/managers/loading_manager.dart';
import 'package:card_sync_ai/managers/managers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_gemini/flutter_gemini.dart';
import 'package:logger/logger.dart';
import 'package:oktoast/oktoast.dart';
import 'package:rx_storage_utils/rx_storage_utils.dart';

import '../configs/api_manager.dart';
import '../constants/api_endpoints.dart';
import '../screens/home_screen.dart';

class AuthService extends GetxController {
  // Flag to prevent multiple simultaneous auth attempts
  bool _isAuthenticating = false;

  // Track if initial load has been processed
  bool _initialLoadProcessed = false;

  // Logger instance
  final _logger = Logger();
  final bool _debugMode = true;

  @override
  void onInit() {
    // Enable debug mode for detailed storage logs - set to true when debugging auth issues
    RxStorageUtils.setDebugMode(false, trackTiming: true);
    _initializeStorage();
    super.onInit();
  }

  // Authentication state
  final Rx<LoginCredentialModel?> _loginCredentials =
      Rx<LoginCredentialModel?>(null);
  Rx<LoginCredentialModel?> get loginCredentials => _loginCredentials;

  // Initialization flag to prevent multiple auth attempts
  final RxBool _isAuthInit = RxBool(false);
  RxBool get isAuthInit => _isAuthInit;

  // Computed property for authentication status
  RxBool get isAuthenticated => RxBool(_loginCredentials.value != null);

  /// Initialize storage binding for credentials
  Future<void> _initializeStorage() async {
    await RxStorageUtils.bindReactiveValue<LoginCredentialModel?>(
      key: "loginCredentials",
      rxValue: _loginCredentials,

      // Only update storage when credentials change through sign-in/sign-out
      onUpdate: (data) {
        // print("Storage onUpdate called with data: ${data?.toJson()}");
        // No extra action needed, storage is updated automatically
      },

      // Handler for initial data load from database
      onInitialLoadFromDb: (data) async {
        // print(
        //     "Storage onInitialLoadFromDb called with data: ${data?.toJson()}");

        // Prevent multiple initializations
        if (_initialLoadProcessed) {
          // _log("Initial load already processed, ignoring duplicate callback");
          return;
        }

        // _log("Setting _initialLoadProcessed flag to true");
        _initialLoadProcessed = true;

        if (data != null) {
          // _log("Found stored credentials, processing");
          // Process stored credentials without triggering storage updates
          await _processStoredCredentials(data);
        } else {
          // _log("No stored credentials found, setting isAuthInit=true");
          // No stored credentials, just mark initialization as complete
          _isAuthInit.value = true;
        }

        // _log("onInitialLoadFromDb processing completed");
      },

      toRawData: (data) {
        // _log("Converting credentials to raw data: ${data?.toJson()}");
        return data?.toJson();
      },

      fromRawData: (data) {
        // _log("Creating credentials from raw data: $data");
        return data != null ? LoginCredentialModel.fromJson(data) : null;
      },

      // Prevent auto-sync during initial load to avoid circular updates
      autoSync: false,
    );

    // _log("Storage binding complete");
  }

  /// Handle stored credentials on app startup
  Future<void> _processStoredCredentials(
      LoginCredentialModel credentials) async {
    try {
      // ✅ FIX: Initialize Gemini IMMEDIATELY from stored credentials so it's
      // available even before the network login call completes.
      if (credentials.geminiApi.isNotEmpty) {
        Gemini.init(apiKey: credentials.geminiApi);
        print('[AuthService] Gemini initialized from stored credentials.');
      } else {
        print(
            '[AuthService] WARNING: No stored Gemini API key. Gemini will not work until login completes.');
      }

      // Restore credentials to state so the app can use them immediately
      _loginCredentials.value = credentials;

      // Then refresh in the background with a fresh network login
      signIn(
        db: credentials.db,
        email: credentials.email,
        password: credentials.password,
        baseUrl: credentials.baseUrl,
        urlScheme: credentials.urlScheme,
        isInitialLoad: true,
      );
    } catch (e) {
      print('[AuthService] Error in _processStoredCredentials: $e');
      await signOut(showMessage: false);
    } finally {
      _isAuthenticating = false;
    }
  }

  /// Validates stored credentials in background without blocking app initialization
  // Future<void> _validateStoredCredentials(
  //     LoginCredentialModel credentials) async {
  //   // Implement a lightweight validation method here if needed
  //   // For example, make a profile API call or token validation
  //   // If validation fails, call signOut(showMessage: false)
  // }

  /// Sign in with credentials
  Future<LoginCredentialModel?> signIn({
    required String db,
    required String email,
    required String password,
    required String baseUrl,
    required String urlScheme,
    bool isInitialLoad = false,
  }) async {
    _isAuthenticating = true;

    try {
      // await Future.delayed(Duration(seconds: 10));
      //
      final String dynamicServerUrl = '$urlScheme://$baseUrl';

      // Commenting out Odoo RPC authentication - using custom API instead
      /*
      print("========== ODOO RPC AUTHENTICATION ==========");
      print("Server URL: $dynamicServerUrl/api/auth/login");
      print("Database: $db");
      print("Username: $email");
      print("============================================");
      
      OdooRpcApiManager.configure(
        authMode: OdooAuthMode.session,
        serverUrl: dynamicServerUrl,
        database: db,
        username: email,
        password: password,
      );
      
      final odooUser = await OdooRpcApiManager.authenticate();
      //

      print("base url : $dynamicServerUrl");
      print("db : $db");
      print("email : $email");
      print("password : $password");

      print("Odoo RPC Result:");
      print("  isOdooRpc: ${odooUser.isOdooRpc}");
      print("  isError: ${odooUser.isError}");
      print("  rawData: ${odooUser.rawData}");

      if (odooUser.isError) {
        print("ERROR: Odoo RPC authentication failed!");
        print("Error details: ${odooUser.rawData}");
        showToast(
          "Invalid credentials or database not found",
          // idSuccess: false,
        );
        return null;
      }

      // Extract session ID from Odoo RPC response - it's already available
      if (odooUser.data != null &&
          (OdooRpcApiManager.currentSessionId?.isNotEmpty ?? false)) {
        if (kDebugMode) {
          print(
              "Session ID from Odoo RPC: ${OdooRpcApiManager.currentSessionId}");
        }
      }
      */

      // Configure OdooRpcApiManager for session management (without authentication)
      OdooRpcApiManager.configure(
        authMode: OdooAuthMode.session,
        serverUrl: dynamicServerUrl,
        database: db,
        username: email,
        password: password,
      );

      //
      final String fullApiUrl = '${dynamicServerUrl}/api/${ApiEndpoints.login}';

      print("========== LOGIN API REQUEST (NEW SPEC) ==========");
      print("Full API URL: $fullApiUrl");
      print("Database: $db");
      print("Request Headers:");
      print("  Content-Type: application/json");
      print("  X-Odoo-Database: $db");
      print("Request Body:");
      print("  {");
      print("    \"login\": \"$email\",");
      print("    \"password\": \"***\"");
      print("  }");
      print("Expected Response:");
      print("  {");
      print("    \"success\": true/false,");
      print("    \"message\": \"...\",");
      print("    \"token\": \"...\",");
      print("    \"gemini_api\": \"...\"");
      print("  }");
      print("==================================================");

      final apiResponse = await ApiManager.postRequest(
        endPoint: fullApiUrl,
        isFullUrl: true, // Use the full URL we constructed
        // Enable logging to see full request
        showLog: true,
        database: db, // Pass database to ensure X-Odoo-Database header is sent
        data: {
          "login": email,
          "password": password,
        },
      );

      //!
      // Extract session ID from cookies with proper error handling (as backup)
      String nSessionId = '';

      // Get all headers and look for set-cookie
      final responseHeaders = apiResponse.rawResponse?.headers;
      if (kDebugMode) print("All response headers: $responseHeaders");

      // Check for set-cookie header (case-insensitive)
      String? cookieValue;
      if (responseHeaders != null) {
        for (final entry in responseHeaders.entries) {
          if (entry.key.toLowerCase() == 'set-cookie') {
            cookieValue = entry.value;
            if (kDebugMode) print("Found set-cookie header: $cookieValue");
            break;
          }
        }
      }

      if (cookieValue != null && cookieValue.isNotEmpty) {
        // Split by comma to handle multiple cookies in one header
        final cookies = cookieValue.split(',');

        for (String cookie in cookies) {
          final trimmedCookie = cookie.trim();
          if (trimmedCookie.startsWith('session_id=')) {
            final parts = trimmedCookie.split('=');
            if (parts.length >= 2) {
              // Extract value and remove any trailing attributes (like path, domain, etc.)
              nSessionId = parts.sublist(1).join('=').split(';')[0].trim();
              break;
            }
          }
        }
      }

      // Use the extracted session ID only if we don't already have one from Odoo RPC
      if (nSessionId.isNotEmpty &&
          (OdooRpcApiManager.currentSessionId?.isEmpty ?? true)) {
        OdooRpcApiManager.setSessionId(nSessionId);
        if (kDebugMode) print("Session ID extracted from custom API cookies");
      } else if (OdooRpcApiManager.currentSessionId?.isNotEmpty ?? false) {
        if (kDebugMode) print("Using session ID from Odoo RPC authentication");
      } else {
        if (kDebugMode) print("Warning: No valid session_id found in cookies");
      }
      //!

      // The API returns data directly in body, not under a 'result' key
      final result = apiResponse.body;

      if (result['success'] == true) {
        // Create new credentials model
        final newCredentials = LoginCredentialModel(
          db: db,
          email: email,
          password: password,
          token: result['token'],
          geminiApi: result['gemini_api'] is String ? result['gemini_api'] : '',
          name: result['name'] ?? "",
          userId: result['user_id'] ?? 0,
          baseUrl: baseUrl,
          urlScheme: urlScheme,
        );
        // Update local state
        _loginCredentials.value = newCredentials;

        // ✅ FIX: Always re-initialize Gemini on every successful login
        // (covers both initial login and background session refresh).
        if (newCredentials.geminiApi.isNotEmpty) {
          Gemini.init(apiKey: newCredentials.geminiApi);
          print(
              '[AuthService] Gemini re-initialized with fresh API key from server. Key starts with: ${newCredentials.geminiApi.substring(0, 8)}...');
        } else {
          print(
              '[AuthService] ❌ Server returned empty gemini_api! Check your backend \'gemini_api\' field in the login response.');
        }

        if (!isInitialLoad) {
          // Show detailed login response
          print("========== LOGIN RESPONSE ==========");
          print("Success: ${result['success']}");
          print("Message: ${result['message']}");
          print(
              "Token: ${result['token']?.toString().substring(0, 30)}..."); // Show first 30 chars
          print("Gemini API: ${result['gemini_api']}");
          print("User ID: ${result['user_id']}");
          print("Name: ${result['name']}");
          print("====================================");

          showToast("${result['message']}");

          // Dismiss any loading dialogs before navigation
          LoadingManager.dismissLoading();

          // Navigate to home screen after successful login
          Get.offAllNamed(HomeScreen.routeName);
        }
      } else if (result['success'] == false) {
        if (!isInitialLoad) {
          showToast("${result['message']}");
        }
        await signOut(showMessage: false);
        return null;
      } else {}

      return _loginCredentials.value;
    } catch (e) {
      if (!isInitialLoad) {
        showToast("Login failed: $e");
      }
      // await signOut(showMessage: false);
      return null;
    } finally {
      _isAuthenticating = false;

      _isAuthInit.value = true;
    }
  }

  /// Sign in with debug credentials
  Future<LoginCredentialModel?> debugSignIn() async {
    return await signIn(
      db: AppConstant.debugDB,
      email: AppConstant.debugEmail,
      password: AppConstant.debugPassword,
      baseUrl: AppConstant.apiHostName,
      urlScheme: AppConstant.apiScheme,
    );
  }

  /// Get all available databases
  Future<List<String>> getAllDb({String? baseUrl, String? urlScheme}) async {
    try {
      // Use provided URL or fall back to stored credentials or default
      final String serverUrl = baseUrl != null && urlScheme != null
          ? '$urlScheme://$baseUrl'
          : _loginCredentials.value?.fullBaseUrl ??
              '${AppConstant.apiScheme}://${AppConstant.apiHostName}';

      // Use the databaseEndpoint from ApiEndpoints (public/config)
      final String fullEndpoint = '$serverUrl/${ApiEndpoints.databaseEndpoint}';

      print("========== FETCHING DATABASES ==========");
      print("Endpoint: $fullEndpoint");
      print("=========================================");

      final apiResponse = await ApiManager.getRequest(
        endPoint: fullEndpoint,
        isFullUrl: true,
        showLog: true,
      );

      print("========== DATABASE RESPONSE ==========");
      print("Status Code: ${apiResponse.statusCode}");
      print("Response Body: ${apiResponse.body}");
      print("========================================");

      // Try to parse the response - adapt based on actual API response format
      List<String> result = [];

      final body = apiResponse.body;
      if (body is Map) {
        // Check for 'db_name' key (your API format) - can be List or String
        if (body['db_name'] != null) {
          if (body['db_name'] is List) {
            result =
                (body['db_name'] as List).map((e) => e.toString()).toList();
          } else if (body['db_name'] is String) {
            // Handle single database as string
            result = [body['db_name'] as String];
          }
        }
        // Check for 'result' key (Odoo standard format)
        else if (body['result'] is List) {
          result = (body['result'] as List).map((e) => e.toString()).toList();
        }
        // Check for 'databases' key
        else if (body['databases'] is List) {
          result =
              (body['databases'] as List).map((e) => e.toString()).toList();
        }
        // Check for 'db_list' key
        else if (body['db_list'] is List) {
          result = (body['db_list'] as List).map((e) => e.toString()).toList();
        }
        // Check for 'data' key
        else if (body['data'] is List) {
          result = (body['data'] as List).map((e) => e.toString()).toList();
        }
      } else if (body is List) {
        result = body.map((e) => e.toString()).toList();
      }

      print("Parsed databases: $result");
      return result;
    } catch (e) {
      print("Error fetching databases: $e");
      return [];
    }
  }

  /// Sign out and clear credentials
  Future<void> signOut({bool showMessage = true}) async {
    _loginCredentials.value = null;

    if (showMessage) {
      showToast("Logged out successfully");
    }
  }
}
