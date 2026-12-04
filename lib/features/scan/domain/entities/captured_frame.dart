import 'dart:typed_data';

/// A camera frame in a platform-friendly grayscale representation.
///
/// Keeping bytes and dimensions together lets native detectors avoid copying
/// an RGBA frame on every preview tick.
class CapturedFrame {
  const CapturedFrame({
    required this.bytes,
    required this.width,
    required this.height,
    this.sourceFormat = 'gray',
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String sourceFormat;
}
