import 'dart:convert';
import 'dart:typed_data';

import 'package:card_sync_ai/configs/api_manager.dart';
import 'package:card_sync_ai/constants/field_const.dart';
import 'package:card_sync_ai/models/models.dart';
import 'package:card_sync_ai/models/source_model.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oktoast/oktoast.dart';
import 'package:rx_storage_utils/rx_storage_utils.dart';

import '../models/schedule_model.dart';
import '../screens/home_screen.dart';

class BusinessCardService extends GetxController {
  @override
  void onInit() {
    _initializeStorage();
    super.onInit();
  }

  final RxList<BusinessCardModel> _businessCardList =
      RxList<BusinessCardModel>([]);

  RxList<BusinessCardModel> get businessCardList => _businessCardList;

  void setCardList({required List<BusinessCardModel> cardList}) {
    _businessCardList.value = cardList;
  }

  void reloadCardList() {
    List<BusinessCardModel> newCardList = [];
    for (final card in _businessCardList) {
      newCardList.add(card);
    }
    _businessCardList.value = [...newCardList];
  }

  final _storageUtil = RxStorageUtils();

  Future<void> _initializeStorage() async {
    // final data = await _readFromStorage();
    // if (data == null) {
    //   await _writeToStorage([]);
    // } else {
    //   _businessCardList.value =
    //       (data as List).map((e) => BusinessCardModel.fromJson(e)).toList();
    //   await _writeToStorage(
    //       _businessCardList.map((item) => item.toJson()).toList());
    // }
    // _businessCardList.listen((cardList) async {
    //   await _writeToStorage(cardList.map((item) => item.toJson()).toList());
    // });
    RxStorageUtils.bindReactiveListValue<BusinessCardModel>(
      key: "businessCardList",
      rxList: _businessCardList,
      itemFromRawData: (p0) => BusinessCardModel.fromJson(p0),
      itemToRawData: (p0) => p0.toJson(),
      onInitialLoadFromDb: (p0) {
        if (p0 == null) {
          // _businessCardList.value = [];
        }
        _businessCardList.value = p0!;
      },
      onUpdate: (data) {},
      autoSync: true,
    );
  }

  Future<dynamic> _readFromStorage() async {
    return await GetStorage().read(FieldConst.businessCardList);
  }

  Future<void> _writeToStorage(List<dynamic> data) async {
    await GetStorage().write(FieldConst.businessCardList, data);
  }

  void addCard({required BusinessCardModel businessCard}) {
    _businessCardList.add(businessCard);
  }

  void updateCard({required BusinessCardModel newCard}) {
    final index = _businessCardList.indexWhere((card) => card.id == newCard.id);
    if (index != -1) {
      _businessCardList[index] = newCard;
    }
  }

  void addCardIfExitingUpdateCard({required BusinessCardModel newCard}) {
    final index = _businessCardList.indexWhere((card) => card.id == newCard.id);
    if (index != -1) {
      _businessCardList[index] = newCard;
    } else {
      _businessCardList.add(newCard);
    }
  }

  void removeCard({required BusinessCardModel businessCard}) {
    _businessCardList.remove(businessCard);
  }

  Future<int?> addToOdoo({required BusinessCardModel businessCard}) async {
    bool isUpdate = businessCard.leadId != null;
    final Map<String, dynamic> json = {};

    for (final a in businessCard.toJson().entries) {
      json[a.key] = a.value ?? "";
    }

    json[FieldConst.image] = businessCard.image;

    final apiResponse = await ApiManager.request(
      type: isUpdate ? RequestType.put : RequestType.post,
      endPoint:
          isUpdate ? "lead_update/${businessCard.leadId!}" : "lead_submit",
      data: json,
    );
    showToast("${apiResponse.body['message']}");
    // final result = apiResponse.body['success'] == true;
    final leadId = int.tryParse("${apiResponse.body['lead_id']}");
    return leadId;
  }

  Future<List<SourceModel>> getSourceList() async {
    final apiResponse = await ApiManager.getRequest(
      endPoint: "source",
    );
    // showToast("${apiResponse.body['message']}");

    final result = apiResponse.body['success'] == true;
    final sourceList = (apiResponse.body['data'] as List)
        .map(
          (e) => SourceModel.fromJson(e),
        )
        .toList();
    return sourceList;
  }

  Future<bool> sourceAddInLead({
    required String leadId,
    required String sourceName,
  }) async {
    final apiResponse = await ApiManager.postRequest(
      endPoint: "source",
      data: {
        "lead_id": leadId.toString(),
        "source_name": sourceName,
      },
    );
    // showToast("${apiResponse.body['message']}");
    final result = apiResponse.body['result'] == true;
    return result;
  }

  //
  // activities
  Future<List<ActivityModel>> getActivitiesList() async {
    final apiResponse = await ApiManager.getRequest(
      endPoint: "activities",
    );
    // showToast("${apiResponse.body['message']}");

    final result = apiResponse.body['success'] == true;
    final sourceList = (apiResponse.body['data'] as List)
        .map(
          (e) => ActivityModel.fromJson(e),
        )
        .toList();
    return sourceList;
  }

  //
  // activities
  Future<List<AssignModel>> getAssignList() async {
    final apiResponse = await ApiManager.getRequest(
      endPoint: "assign_to",
    );
    // showToast("${apiResponse.body['message']}");

    final result = apiResponse.body['success'] == true;
    final sourceList = (apiResponse.body['data'] as List)
        .map(
          (e) => AssignModel.fromJson(e),
        )
        .toList();
    return sourceList;
  }

  //
  //
  Future<bool> setActivityToLead(
      {required ScheduleFormModel data, required String leadId}) async {
    /*


    "lead_id": "28089",
    "activity_name": "Call",
    "summary": "test1234",
    "note": "Lorem ipsum",
    "assign_to": "20",
    "due_date": "2025-02-22"
    
     */
    final apiResponse = await ApiManager.postRequest(
      endPoint: "set_activities",
      data: {
        "lead_id": leadId,
        "activity_name": data.activityType,
        "summary": data.summary,
        "note": data.note,
        "assign_to": data.assignedToId,
        "due_date": data.dueDate.toIso8601String(),
      },
    );
    // showToast("${apiResponse.body['message']}");

    final result = apiResponse.body['success'] == true;
    // final sourceList = (apiResponse.body['data'] as List)
    //     .map(
    //       (e) => AssignModel.fromJson(e),
    //     )
    //     .toList();
    return result;
  }

  // Store the original list for filtering
  final RxList<BusinessCardModel> _allBusinessCards =
      RxList<BusinessCardModel>([]);

  void applyFilter(FilterOption filter) {
    // If _allBusinessCards is empty, populate it first
    if (_allBusinessCards.isEmpty && _businessCardList.isNotEmpty) {
      _allBusinessCards.assignAll(_businessCardList);
    }

    // Apply the filter
    switch (filter) {
      case FilterOption.all:
        // Show all cards
        _businessCardList.assignAll(_allBusinessCards);
        break;
      case FilterOption.drafts:
        // Show only draft cards (saved to draft but not to Odoo)
        _businessCardList.assignAll(_allBusinessCards
            .where(
                (card) => card.savedToDraft == true && card.savedToOdoo != true)
            .toList());
        break;
      case FilterOption.synced:
        // Show only synced cards
        _businessCardList.assignAll(_allBusinessCards
            .where((card) => card.savedToOdoo == true)
            .toList());
        break;
      case FilterOption.recent:
        // Show most recent cards
        final recentCards = List<BusinessCardModel>.from(_allBusinessCards);
        recentCards.sort((a, b) => (b.createdAt).compareTo(a.createdAt));
        _businessCardList.assignAll(recentCards.take(10).toList());
        break;
    }
  }
}

String? convertImageToBase64(Uint8List? image) {
  if (image == null) return null;
  return base64Encode(image);
}

Uint8List? convertBase64ToImage(String? base64String) {
  if (base64String == null) return null;
  return base64Decode(base64String);
}
