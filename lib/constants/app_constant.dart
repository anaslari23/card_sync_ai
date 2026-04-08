import 'package:card_sync_ai/app_info.dart';

class AppConstant {
  //
  static const String appName = AppInfo.appName;
  static const String appTitle = 'CardSyncAI';
  static const String appShortDescription =
      'AI-Powered Business Card Scanning for Odoo, Powered by Primacy Infotech';
  // static const bool _isLiveHost = true;
  // static const String _localApiHost = '192.168.1.5:7017';
  // static const String _liveApiHost = 'app.primacyinfotech.com';
  static const String apiScheme = AppInfo.urlScheme;
  static const String apiHostName = AppInfo.hostname;
  static const String header = 'X-Odoo-Database';

  // http://192.168.1.34:7017/  http://192.168.1.13:7017/
  // 136.144.29.237:7070, 192.168.1.14:7017 app.primacyinfotech.com
  // http://136.144.29.237:7070/web/database/selector
  static const String odooServerUrl = '$apiScheme://$apiHostName';
  static const String apiBaseUrl = '$odooServerUrl/api/';
  //
  static const debugDB = "primacy";
  static const debugEmail = "jayadrata@primacyinfotech.com";
  static const debugPassword = "Pifad@2023";

  static const String logoPng = 'assets/logo.jpeg';
  static const String iconPng = 'assets/icon.jpg';
  //
  // static const packageName = "com.primacyinfotech.cardsyncai";
  // static const iosPackageName = packageName;
  // static const androidPackageName = packageName;
  //

  // Add the Odoo database name constant
  static const String odooDatabase = 'your_odoo_database_name';
}

// piadmin
// Piod@2023@18
