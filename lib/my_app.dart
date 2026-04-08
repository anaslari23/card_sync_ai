import 'package:card_sync_ai/configs/app_theme.dart';
import 'package:card_sync_ai/configs/route_config.dart';
import 'package:card_sync_ai/constants/app_constant.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/services/auth_service.dart';
import 'package:card_sync_ai/services/lead_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:oktoast/oktoast.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // This widget is the root of your application.
  //

  void _setAllDependencies() {
    Get.put(BusinessCardService());
    Get.put(AuthService());
    Get.put(LeadService());
    // Get.put(IdService());
  }

  void _configureEasyLoading() {
    EasyLoading.instance
      ..indicatorType = EasyLoadingIndicatorType.ring
      ..loadingStyle = EasyLoadingStyle.custom
      ..indicatorSize = 45.0
      ..backgroundColor = Colors.white.withOpacity(0.9)
      ..indicatorColor = AppTheme.primaryColor
      ..progressColor = AppTheme.primaryColor
      ..textColor = AppTheme.primaryColor
      ..maskColor = Colors.black.withOpacity(0.15)
      ..userInteractions = false
      ..dismissOnTap = false
      ..boxShadow = [
        BoxShadow(
          color: Colors.black12,
          blurRadius: 10.0,
          spreadRadius: 1.0,
        )
      ]
      ..successWidget = Icon(
        Icons.check_circle_outline,
        color: Colors.green.shade600,
        size: 32.0,
      )
      ..errorWidget = Icon(
        Icons.error_outline,
        color: Colors.red.shade600,
        size: 32.0,
      );
  }

  @override
  void initState() {
    _setAllDependencies();
    _configureEasyLoading();
    AppForceUpdate.checkForceUpdate();

    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  //
  @override
  Widget build(BuildContext context) {
    // Set status bar color for both Android and iOS
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      // For Android
      statusBarColor: AppTheme.primaryColor,
      statusBarIconBrightness: Brightness.light,
    ));
    return OKToast(
      textPadding: const EdgeInsets.symmetric(
        vertical: 13,
        horizontal: 20,
      ),
      position: ToastPosition.bottom,
      backgroundColor: Colors.white,
      textStyle: const TextStyle(
        color: Colors.black,
      ),
      child: GetMaterialApp(
        debugShowCheckedModeBanner: false,
        title: AppConstant.appName,
        builder: EasyLoading.init(
          builder: (context, child) {
            return child!;
          },
        ),
        theme: AppTheme.getLightTheme(),
        getPages: RouteConfig.getPages,
        initialRoute: RouteConfig.routeName,
      ),
    );
  }
}
