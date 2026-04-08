import 'dart:typed_data';

import 'package:card_sync_ai/widgets/image_source_picker_widget.dart';
import 'package:card_sync_ai/screens/camera_scan_screen.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pro_image_editor/core/models/editor_callbacks/pro_image_editor_callbacks.dart';
import 'package:pro_image_editor/core/models/editor_configs/pro_image_editor_configs.dart';
import 'package:pro_image_editor/features/main_editor/main_editor.dart';

import 'compress_image.dart';

class ImageHandler {
  /// Captures an image from camera or gallery
  /// If source is null, shows a beautiful UI to select camera or gallery
  static Future<dynamic> captureImage({
    ImageSource? source,
    bool enableEditing = false,
    bool compressImage = true,
  }) async {
    // If source is null, show the image source picker UI
    if (source == null) {
      final inputSource = await showImageSourcePicker();
      if (inputSource == null) return null; // User canceled the selection

      // Convert InputSource to ImageSource
      switch (inputSource) {
        case InputSource.camera:
          source = ImageSource.camera;
          break;
        case InputSource.gallery:
          source = ImageSource.gallery;
          break;
        case InputSource.qr:
          return null; // QR handling should be done separately
      }
    }

    Uint8List? imageBytes;
    dynamic captureResult;

    if (source == ImageSource.camera) {
      captureResult = await Get.toNamed(CameraScanScreen.routeName);
      if (captureResult is Map) {
        imageBytes = captureResult['bytes'] as Uint8List?;
      } else {
        imageBytes = captureResult as Uint8List?;
      }
    } else {
      final picker = ImagePicker();
      final pickedImage = await picker.pickImage(source: source);

      if (pickedImage == null) {
        print('No image selected');
        return null;
      }

      // Read image bytes
      imageBytes = await pickedImage.readAsBytes();
      captureResult = imageBytes;
    }

    if (imageBytes == null) return null;

    // If editing is not enabled, return the result directly (with compressed bytes if needed)
    if (!enableEditing) {
      if (compressImage) {
        final compressed = await compress(imageBytes);
        if (captureResult is Map) {
          captureResult['bytes'] = compressed;
        } else {
          captureResult = compressed;
        }
      }
      return captureResult;
    }

    // Open image editor
    final editedImage = await Get.to<Uint8List>(
      fullscreenDialog: true,
      ProImageEditor.memory(
        imageBytes,
        configs: const ProImageEditorConfigs(),
        callbacks: ProImageEditorCallbacks(
          onImageEditingComplete: (bytes) async {
            // Ensure we're returning properly from the callback
            Get.back(result: bytes);
            return;
          },
        ),
      ),
    );

    if (editedImage == null) return null;

    // Return compressed or uncompressed image
    return compressImage ? await compress(editedImage) : editedImage;
  }

  /// Shows a beautiful UI to select camera, gallery, or QR scanner
  static Future<InputSource?> showImageSourcePicker() async {
    return await Get.bottomSheet<InputSource>(
      ImageSourcePickerWidget(),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }

  /// Compress image bytes
  static Future<Uint8List> compress(Uint8List imageBytes) async {
    // Ensure we're returning a value
    return await compressImage(imageBytes);
  }
}
