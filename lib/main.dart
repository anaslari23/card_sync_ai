import 'package:card_sync_ai/my_app.dart';
import 'package:flutter/material.dart';
import 'package:rx_storage_utils/rx_storage_utils.dart';

void main() async {
  //
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  await Future.wait([
    RxStorageUtils.initStorage(),
  ]);
  //
  runApp(const MyApp());
  //
}

// jayadrata@primacyinfotech.com  
// Pifad@2023
//