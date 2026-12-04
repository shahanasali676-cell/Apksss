import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../entities/export_options.dart';

class ExportResult {
  const ExportResult({required this.pdfPath, required this.imagePaths});
  final String? pdfPath;
  final List<String> imagePaths;
}

class ExportService {
  ExportService({Future<Directory> Function()? rootProvider})
      : _rootProvider = rootProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _rootProvider;

  Future<ExportResult> export({
    required String title,
    required List<Uint8List> imageBytes,
    required ExportOptions options,
  }) async {
    if (imageBytes.isEmpty) {
      throw const FormatException('At least one page is required for export.');
    }
    final root = await _rootProvider();
    final directory = Directory(path.join(root.path, 'ScanPro', 'Documents'));
    await directory.create(recursive: true);
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
    final safeTitle = _safeTitle(title);

    String? pdfPath;
    if (options.choice == ExportChoice.pdf || options.choice == ExportChoice.both) {
      final document = pw.Document();
      final format = switch (options.pageSize) {
        PdfPageSize.a4 => PdfPageFormat.a4,
        PdfPageSize.letter => PdfPageFormat.letter,
        PdfPageSize.legal => PdfPageFormat.legal,
        PdfPageSize.auto => PdfPageFormat.a4,
      };
      final pageFormat = options.orientation == PdfPageOrientation.portrait
          ? format
          : PdfPageFormat(width: format.height, height: format.width);
      for (final bytes in imageBytes) {
        document.addPage(
          pw.Page(
            pageFormat: pageFormat,
            build: (context) => pw.Center(
              child: pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain),
            ),
          ),
        );
      }
      final file = File(path.join(directory.path, '$safeTitle-$stamp.pdf'));
      await file.writeAsBytes(await document.save(), flush: true);
      pdfPath = file.path;
    }

    final imagePaths = <String>[];
    if (options.choice == ExportChoice.image || options.choice == ExportChoice.both) {
      for (var index = 0; index < imageBytes.length; index++) {
        final suffix = imageBytes.length == 1 ? '' : '-${index + 1}';
        final file = File(
          path.join(directory.path, '$safeTitle-$stamp$suffix.jpg'),
        );
        await file.writeAsBytes(imageBytes[index], flush: true);
        imagePaths.add(file.path);
      }
    }
    return ExportResult(pdfPath: pdfPath, imagePaths: imagePaths);
  }

  String _safeTitle(String value) {
    final sanitized = value
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9 _-]'), '')
        .replaceAll(RegExp(r'\s+'), '-');
    return sanitized.isEmpty ? 'Scan' : sanitized;
  }
}
