/// Enum representing different sources from which a business card can be created
enum CardSource {
  /// Card created from camera capture
  camera('Camera'),

  /// Card created from gallery selection
  gallery('Gallery'),

  /// Card created from QR code scan
  qrCode('QR Code'),

  /// Card created manually
  manual('Manual'),

  /// Unknown or legacy source
  unknown('Unknown');

  const CardSource(this.displayName);

  /// Human-readable display name for the source
  final String displayName;

  /// Creates CardSource from string value
  /// Returns [CardSource.unknown] for unrecognized values
  static CardSource fromString(String? source) {
    if (source == null) return CardSource.unknown;

    switch (source.toLowerCase().trim()) {
      case 'camera':
        return CardSource.camera;
      case 'gallery':
        return CardSource.gallery;
      case 'qr code':
      case 'qrcode':
      case 'qr':
        return CardSource.qrCode;
      case 'manual':
        return CardSource.manual;
      default:
        return CardSource.unknown;
    }
  }

  /// Converts to string for storage/API
  String toStorageString() => displayName;

  /// Check if this source supports back side scanning
  bool get supportsBackSideScanning {
    switch (this) {
      case CardSource.camera:
      case CardSource.gallery:
        return true;
      case CardSource.qrCode:
      case CardSource.manual:
      case CardSource.unknown:
        return false;
    }
  }

  /// Check if this source is from QR code
  bool get isQrCode => this == CardSource.qrCode;

  /// Check if this source supports image capture
  bool get supportsImageCapture {
    switch (this) {
      case CardSource.camera:
      case CardSource.gallery:
        return true;
      case CardSource.qrCode:
      case CardSource.manual:
      case CardSource.unknown:
        return false;
    }
  }
}
