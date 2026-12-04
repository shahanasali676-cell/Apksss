import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/spacing/spacing.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.title,
    required this.previewBytes,
    required this.pdfPath,
    required this.imagePaths,
  });

  final String title;
  final Uint8List previewBytes;
  final String? pdfPath;
  final List<String> imagePaths;

  Future<void> _share(BuildContext context) async {
    final path = pdfPath ?? (imagePaths.isEmpty ? null : imagePaths.first);
    if (path == null) return;
    await Share.shareXFiles([XFile(path)], text: title);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan complete'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Column(
            children: [
              const Icon(Icons.check_circle_rounded, size: 48, color: Color(0xFF18A66B)),
              const SizedBox(height: Spacing.sm),
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: Spacing.lg),
              Expanded(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Image.memory(previewBytes, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.menu_book_rounded),
                      label: const Text('Reader'),
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _share(context),
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                  icon: const Icon(Icons.document_scanner_rounded),
                  label: const Text('Scan another'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
