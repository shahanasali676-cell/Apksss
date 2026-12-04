import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design/spacing/spacing.dart';
import '../../../features/library/application/library_controller.dart';
import '../../../features/library/domain/entities/library_document.dart';
import '../../domain/entities/export_options.dart';
import '../../domain/services/export_service.dart';
import 'result_screen.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({
    super.key,
    required this.title,
    required this.imageBytes,
    required this.originalBytes,
    required this.initialChoice,
  });

  final String title;
  final List<Uint8List> imageBytes;
  final List<Uint8List> originalBytes;
  final ExportChoice initialChoice;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  final ExportService _service = ExportService();
  late final TextEditingController _titleController;
  late ExportChoice _choice;
  PdfPageSize _pageSize = PdfPageSize.auto;
  PdfOrientation _orientation = PdfOrientation.portrait;
  ExportQuality _quality = ExportQuality.balanced;
  bool _searchable = true;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.title);
    _choice = widget.initialChoice;
  }

  Future<void> _export() async {
    setState(() => _processing = true);
    try {
      final options = ExportOptions(
        choice: _choice,
        pageSize: _pageSize,
        orientation: _orientation,
        quality: _quality,
        searchable: _searchable,
      );
      final result = await _service.export(
        title: _titleController.text,
        imageBytes: widget.imageBytes,
        options: options,
      );
      final id = const Uuid().v4();
      if (result.pdfPath != null) {
        await ref.read(libraryControllerProvider.notifier).add(
              LibraryDocument(
                id: id,
                title: _titleController.text.trim().isEmpty
                    ? 'Scanned document'
                    : _titleController.text.trim(),
                createdAt: DateTime.now(),
                type: LibraryDocumentType.pdf,
                pageCount: widget.imageBytes.length,
                filePath: result.pdfPath!,
              ),
            );
      }
      for (var index = 0; index < result.imagePaths.length; index++) {
        await ref.read(libraryControllerProvider.notifier).add(
              LibraryDocument(
                id: '$id-image-${index + 1}',
                title: '${_titleController.text.trim()} (image)',
                createdAt: DateTime.now(),
                type: LibraryDocumentType.image,
                pageCount: 1,
                filePath: result.imagePaths[index],
              ),
            );
      }
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            title: _titleController.text.trim(),
            previewBytes: widget.imageBytes.first,
            pdfPath: result.pdfPath,
            imagePaths: result.imagePaths,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Export')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.md),
        children: [
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Document name'),
          ),
          const SizedBox(height: Spacing.lg),
          Text('Output', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          SegmentedButton<ExportChoice>(
            segments: const [
              ButtonSegment(value: ExportChoice.pdf, label: Text('PDF')),
              ButtonSegment(value: ExportChoice.image, label: Text('Image')),
              ButtonSegment(value: ExportChoice.both, label: Text('Both')),
            ],
            selected: {_choice},
            onSelectionChanged: (selection) => setState(() => _choice = selection.first),
          ),
          const SizedBox(height: Spacing.lg),
          Text('PDF page size', style: Theme.of(context).textTheme.titleMedium),
          DropdownButtonFormField<PdfPageSize>(
            value: _pageSize,
            items: const [
              DropdownMenuItem(value: PdfPageSize.auto, child: Text('Auto')),
              DropdownMenuItem(value: PdfPageSize.a4, child: Text('A4')),
              DropdownMenuItem(value: PdfPageSize.letter, child: Text('Letter')),
              DropdownMenuItem(value: PdfPageSize.legal, child: Text('Legal')),
            ],
            onChanged: (value) => setState(() => _pageSize = value ?? PdfPageSize.auto),
          ),
          const SizedBox(height: Spacing.md),
          SegmentedButton<PdfOrientation>(
            segments: const [
              ButtonSegment(
                  value: PdfOrientation.portrait, label: Text('Portrait')),
              ButtonSegment(
                  value: PdfOrientation.landscape, label: Text('Landscape')),
            ],
            selected: {_orientation},
            onSelectionChanged: (selection) =>
                setState(() => _orientation = selection.first),
          ),
          const SizedBox(height: Spacing.lg),
          Text('Quality', style: Theme.of(context).textTheme.titleMedium),
          SegmentedButton<ExportQuality>(
            segments: const [
              ButtonSegment(value: ExportQuality.small, label: Text('Small')),
              ButtonSegment(value: ExportQuality.balanced, label: Text('Balanced')),
              ButtonSegment(value: ExportQuality.high, label: Text('High')),
            ],
            selected: {_quality},
            onSelectionChanged: (selection) =>
                setState(() => _quality = selection.first),
          ),
          const SizedBox(height: Spacing.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Searchable text layer'),
            subtitle: const Text('OCR is prepared in a later phase'),
            value: _searchable,
            onChanged: (value) => setState(() => _searchable = value),
          ),
          const SizedBox(height: Spacing.lg),
          FilledButton.icon(
            onPressed: _processing ? null : _export,
            icon: _processing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            label: const Text('Save document'),
          ),
          const SizedBox(height: Spacing.lg),
        ],
      ),
    );
  }
}
