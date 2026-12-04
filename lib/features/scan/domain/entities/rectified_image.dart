import 'dart:typed_data';

class RectifiedImage {
  const RectifiedImage({
    required this.bytes,
    required this.width,
    required this.height,
    required this.outputWidth,
    required this.outputHeight,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final int outputWidth;
  final int outputHeight;
}
