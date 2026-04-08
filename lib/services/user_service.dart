import 'package:card_sync_ai/configs/api_manager.dart';
import 'package:card_sync_ai/constants/api_endpoints.dart';
import 'package:card_sync_ai/constants/field_const.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:get_storage/get_storage.dart';

class UserService extends GetxController {
  final Rx<String?> _token = Rx<String?>(null);
  Rx<String?> get token => _token;

  @override
  void onInit() {
    super.onInit();
    final storage = GetStorage();
    _token.value = storage.read(FieldConst.token);
  }

  void setToken(String? token) {
    final storage = GetStorage();
    storage.write(FieldConst.token, token);
    _token.value = token;
  }

  Future<ApiResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await ApiManager.postRequest(
      endPoint: ApiEndpoints.login,
      data: {
        FieldConst.db: 'primacy',
        FieldConst.email: email,
        FieldConst.password: password,
      },
    );

    final String? token = response.data[FieldConst.result][FieldConst.token];

    setToken(token);

    return response;
  }

  void logout() async {
    _token.value = null;
  }
}
