import 'package:card_sync_ai/my_app.dart';
import 'package:card_sync_ai/utils/field_classifier.dart';
import 'package:card_sync_ai/utils/scan_logger.dart';
import 'package:flutter/material.dart';
import 'package:rx_storage_utils/rx_storage_utils.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Future.wait([
    RxStorageUtils.initStorage(),
    FieldClassifier.load().then((_) {
      final clf = FieldClassifier.instance;
      if (clf != null) {
        ScanLogger.instance.success('Model', 'MLP loaded ✓ (23 features → 8 classes)');
      } else {
        ScanLogger.instance.error('Model', 'MLP failed to load — using heuristics');
      }
    }).catchError((e) {
      ScanLogger.instance.error('Model', 'MLP load error: $e');
    }),
  ]);
  //
  runApp(const MyApp());
  //
}

