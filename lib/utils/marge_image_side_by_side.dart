import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Model class for passing data to/from isolate
class MergeImageMessage {
  final Uint8List image1;
  final Uint8List image2;
  final SendPort responsePort;
  final int maxWidth;
  final int quality;

  MergeImageMessage(
    this.image1,
    this.image2,
    this.responsePort,
    this.maxWidth,
    this.quality,
  );
}

/// Merges two images side by side with each image taking exactly 50% of the width
///
/// [maxWidth] controls the maximum width of the final image (default: 1920 pixels)
/// [quality] controls the compression quality (1-100, default: 85)
/// Returns empty Uint8List on error. Processes in a separate isolate for better performance.
Future<Uint8List> mergeImagesSideBySide(
  Uint8List image1,
  Uint8List image2, {
  int maxWidth = 1920,
  int quality = 85,
}) async {
  try {
    // Create a ReceivePort for getting the result back from the isolate
    final ReceivePort receivePort = ReceivePort();

    // Spawn the isolate
    final isolate = await Isolate.spawn(
      _mergeImagesInIsolate,
      MergeImageMessage(
          image1, image2, receivePort.sendPort, maxWidth, quality),
    );

    // Wait for the result from the isolate
    final Uint8List result = await receivePort.first as Uint8List;

    // Clean up the isolate and port when done
    receivePort.close();
    isolate.kill(priority: Isolate.immediate);

    return result;
  } catch (e) {
    print('Error in isolate management: $e');
    return Uint8List(0);
  }
}

/// The function that runs in the isolate to perform the image merging
void _mergeImagesInIsolate(MergeImageMessage message) {
  Uint8List result = Uint8List(0);

  try {
    // Decode the images
    final img1 = img.decodeImage(message.image1);
    final img2 = img.decodeImage(message.image2);

    if (img1 == null || img2 == null) {
      print('Error: Failed to decode one or both images');
      message.responsePort.send(result);
      return;
    }

    // Log original image sizes
    print('Original image 1 size: ${img1.width}x${img1.height}');
    print('Original image 2 size: ${img2.width}x${img2.height}');

    // Pre-scale images if they're too large before merging to save memory
    final img1Prescaled = _prescaleImage(img1, message.maxWidth ~/ 2);
    final img2Prescaled = _prescaleImage(img2, message.maxWidth ~/ 2);

    // Calculate dimensions for the merged image - using the prescaled images
    final int targetHeight =
        _calculateOptimalHeight(img1Prescaled, img2Prescaled);
    final int totalWidth = _calculateOptimalWidth(img1Prescaled, img2Prescaled);
    final int halfWidth = totalWidth ~/ 2;

    // Resize each image to exactly 50% of total width while maintaining proper height
    final img1Resized =
        _resizeImageToTargetWidth(img1Prescaled, halfWidth, targetHeight);
    final img2Resized =
        _resizeImageToTargetWidth(img2Prescaled, halfWidth, targetHeight);

    // Create merged image
    final mergedImage = img.Image(width: totalWidth, height: targetHeight);

    // Draw images side by side, each taking exactly 50% of width
    img.compositeImage(mergedImage, img1Resized);
    img.compositeImage(mergedImage, img2Resized, dstX: halfWidth);

    // Scale down final image if it's still too large
    final img.Image finalImage = totalWidth > message.maxWidth
        ? img.copyResize(
            mergedImage,
            width: message.maxWidth,
            height: (targetHeight * (message.maxWidth / totalWidth)).toInt(),
            interpolation: img.Interpolation.average,
          )
        : mergedImage;

    // Log generated image size
    print(
        'Generated merged image size: ${finalImage.width}x${finalImage.height}');

    // Encode the result with specified quality
    result = Uint8List.fromList(img.encodePng(
      finalImage,
      level: 9, // Maximum PNG compression
    ));
  } catch (e) {
    print('Error merging images in isolate: $e');
  }

  // Send the result back to the main isolate
  message.responsePort.send(result);
}

/// Pre-scales an image if it's much larger than needed
img.Image _prescaleImage(img.Image image, int targetWidth) {
  // If image is already small enough, return as is
  if (image.width <= targetWidth * 1.2) {
    return image;
  }

  // Otherwise scale it down to save memory during processing
  final newWidth = targetWidth;
  final newHeight = (image.height * (newWidth / image.width)).toInt();
  return img.copyResize(
    image,
    width: newWidth,
    height: newHeight,
    interpolation: img.Interpolation.average, // Better for downscaling
  );
}

/// Calculates optimal height for both images
int _calculateOptimalHeight(img.Image img1, img.Image img2) {
  // Default to the smaller height to avoid excessive scaling
  return img1.height < img2.height ? img1.height : img2.height;
}

/// Calculates optimal total width for the merged image
int _calculateOptimalWidth(img.Image img1, img.Image img2) {
  // Calculate what width each image would have if scaled to the optimal height
  final int targetHeight = _calculateOptimalHeight(img1, img2);
  final double ratio1 = img1.width / img1.height;
  final double ratio2 = img2.width / img2.height;

  final int width1 = (targetHeight * ratio1).round();
  final int width2 = (targetHeight * ratio2).round();

  // Return double the average of these widths to ensure balanced look
  return ((width1 + width2) ~/ 2) * 2;
}

/// Resizes image to a specific target width and height
img.Image _resizeImageToTargetWidth(
    img.Image image, int targetWidth, int targetHeight) {
  return img.copyResize(
    image,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.average, // Better for downscaling
  );
}
