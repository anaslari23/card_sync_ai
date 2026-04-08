// leads

import 'package:card_sync_ai/exports.dart';

import '../configs/api_manager.dart';

class LeadService extends GetxController {
  //
  @override
  void onInit() {
    // _initializeStorage();
    super.onInit();
  }

  void getLeads() async {
    final apiResponse = await ApiManager.getRequest(
      endPoint: "leads",
    );
  }
}
