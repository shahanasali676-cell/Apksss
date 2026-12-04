import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:scanpro/features/scan/domain/entities/export_options.dart';
import 'package:scanpro/features/scan/domain/services/export_service.dart';

void main() {
  test('exports 20 ordered pages to one balanced PDF under 10 MB', () async {
    final temporary = await Directory.systemTemp.createTemp('scanpro_export_test');
    addTearDown(() => temporary.delete(recursive: true));
    final image = img.Image(width: 600, height: 800);
    img.fill(image, color: img.ColorRgba8(245, 245, 240, 255));
    final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 65));
    final pages = List<Uint8List>.generate(20, (_) => bytes);

    final result = await ExportService(rootProvider: () async => temporary).export(
      title: 'Twenty pages',
      imageBytes: pages,
      options: const ExportOptions(choice: ExportChoice.pdf),
    );

    expect(result.pdfPath, isNotNull);
    final pdf = File(result.pdfPath!);
    expect(await pdf.exists(), isTrue);
    expect(await pdf.length(), lessThan(10 * 1024 * 1024));
    expect(result.imagePaths, isEmpty);
  });
}
