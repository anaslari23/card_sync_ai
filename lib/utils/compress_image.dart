import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get_utils/get_utils.dart';

double getFileSizeInMB(Uint8List data) {
  return data.lengthInBytes / (1024 * 1024);
}

String calculateReduction(int originalSize, int compressedSize) {
  double reduction = ((originalSize - compressedSize) / originalSize) * 100;
  return reduction.toStringAsFixed(2);
}

Future<Uint8List> compressImage(Uint8List list) async {
  if (GetPlatform.isDesktop) {
    return list;
  }
  final originalSize = list.lengthInBytes;

  // ✅ BALANCE: 1280px is enough for crisp business card text.
  // 800px was too small and caused Gemini to misread/hallucinate.
  var result = await FlutterImageCompress.compressWithList(
    list,
    minHeight: 720,
    minWidth: 1280,
    quality: 70,
    rotate: 0,
  );

  final compressedSize = result.lengthInBytes;
  print('Original Size: ${getFileSizeInMB(list).toStringAsFixed(2)} MB');
  print('Compressed Size: ${getFileSizeInMB(result).toStringAsFixed(2)} MB');
  print('Reduction: ${calculateReduction(originalSize, compressedSize)}%');

  return result;
}
