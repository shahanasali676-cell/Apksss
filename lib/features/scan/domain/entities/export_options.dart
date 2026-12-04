enum ExportChoice { pdf, image, both }

enum PdfPageSize { auto, a4, letter, legal }

enum PdfOrientation { portrait, landscape }

enum ExportQuality { small, balanced, high }

class ExportOptions {
  const ExportOptions({
    this.choice = ExportChoice.pdf,
    this.pageSize = PdfPageSize.auto,
    this.orientation = PdfOrientation.portrait,
    this.quality = ExportQuality.balanced,
    this.imageFormat = 'jpg',
    this.searchable = true,
  });

  final ExportChoice choice;
  final PdfPageSize pageSize;
  final PdfOrientation orientation;
  final ExportQuality quality;
  final String imageFormat;
  final bool searchable;
}
