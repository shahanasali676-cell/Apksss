import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum EnhanceFilter { original, auto, magicColor, cleanBw, grayscale, receipt, whiteboard, photo }

class EnhanceSettings {
  const EnhanceSettings({
    this.filter = EnhanceFilter.original,
    this.brightness = 0,
    this.contrast = 0,
    this.sharpness = 0,
    this.shadow = 0,
  });

  final EnhanceFilter filter;
  final double brightness;
  final double contrast;
  final double sharpness;
  final double shadow;
}

class EnhanceService {
  Uint8List apply(Uint8List bytes, EnhanceSettings settings) {
    final source = img.decodeImage(bytes);
    if (source == null) throw const FormatException('The enhanced image is invalid.');
    final output = img.Image(width: source.width, height: source.height);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final pixel = source.getPixel(x, y);
        var r = pixel.r.toDouble();
        var g = pixel.g.toDouble();
        var b = pixel.b.toDouble();
        final luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        switch (settings.filter) {
          case EnhanceFilter.original:
            break;
          case EnhanceFilter.auto:
            r = (r * 1.03 + 4).clamp(0, 255);
            g = (g * 1.01 + 2).clamp(0, 255);
            b = (b * 0.97).clamp(0, 255);
            break;
          case EnhanceFilter.magicColor:
            r = (r * 1.03 + 4).clamp(0, 255);
            g = (g * 1.01 + 2).clamp(0, 255);
            b = (b * 0.97).clamp(0, 255);
            break;
          case EnhanceFilter.cleanBw:
            r = g = b = luminance;
            break;
          case EnhanceFilter.grayscale:
            r = g = b = luminance;
            break;
          case EnhanceFilter.receipt:
            r = g = b = luminance > 175 ? 255 : 0;
            break;
          case EnhanceFilter.whiteboard:
            {
              final boosted = ((luminance - 55) * 1.55).clamp(0, 255);
              r = g = b = boosted;
            }
            break;
          case EnhanceFilter.photo:
            r = (r * 0.96 + 6).clamp(0, 255);
            g = (g * 0.98 + 3).clamp(0, 255);
            b = (b * 1.02).clamp(0, 255);
            break;
        }
        final contrastFactor = (101 + settings.contrast * 1.5) / 100;
        const pivot = 128.0;
        r = ((r - pivot) * contrastFactor + pivot + settings.brightness * 1.8)
            .clamp(0, 255);
        g = ((g - pivot) * contrastFactor + pivot + settings.brightness * 1.8)
            .clamp(0, 255);
        b = ((b - pivot) * contrastFactor + pivot + settings.brightness * 1.8)
            .clamp(0, 255);
        if (settings.shadow > 0) {
          final shadowLift = settings.shadow * 42 * (1 - luminance / 255);
          r = (r + shadowLift).clamp(0, 255);
          g = (g + shadowLift).clamp(0, 255);
          b = (b + shadowLift).clamp(0, 255);
        }
        output.setPixelRgba(x, y, r.round(), g.round(), b.round(), pixel.a.toInt());
      }
    }
    if (settings.sharpness > 0) {
      _sharpen(output, settings.sharpness);
    }
    return Uint8List.fromList(img.encodeJpg(output, quality: 94));
  }

  void _sharpen(img.Image image, double amount) {
    final source = image.clone();
    final amountFactor = amount / 100;
    for (var y = 1; y < image.height - 1; y++) {
      for (var x = 1; x < image.width - 1; x++) {
        final center = source.getPixel(x, y);
        final neighbors = [
          source.getPixel(x - 1, y),
          source.getPixel(x + 1, y),
          source.getPixel(x, y - 1),
          source.getPixel(x, y + 1),
        ];
        final r = (center.r * (1 + 4 * amountFactor) -
                neighbors.map((p) => p.r).reduce((a, b) => a + b) * amountFactor)
            .clamp(0, 255);
        final g = (center.g * (1 + 4 * amountFactor) -
                neighbors.map((p) => p.g).reduce((a, b) => a + b) * amountFactor)
            .clamp(0, 255);
        final b = (center.b * (1 + 4 * amountFactor) -
                neighbors.map((p) => p.b).reduce((a, b) => a + b) * amountFactor)
            .clamp(0, 255);
        image.setPixelRgba(x, y, r.round(), g.round(), b.round(), center.a.toInt());
      }
    }
  }
}
