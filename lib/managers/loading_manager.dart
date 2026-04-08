import 'package:flutter_easyloading/flutter_easyloading.dart';

class LoadingManager {
  static void startLoading({String? message}) {
    EasyLoading.show(
      status: message ?? "Loading...",
      // indicator: SpinKitSquareCircle(),
      maskType: EasyLoadingMaskType.none,
    );
  }

  static void dismissLoading() {
    EasyLoading.dismiss();
  }
}
