import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/design/spacing/spacing.dart';
import '../../domain/entities/export_options.dart';
import '../../domain/services/enhance_service.dart';
import '../export/export_screen.dart';

class EnhanceScreen extends StatefulWidget {
  const EnhanceScreen({
    super.key,
    required this.originalBytes,
    required this.rectifiedBytes,
    this.returnOnly = false,
  });

  final List<Uint8List> originalBytes;
  final List<Uint8List> rectifiedBytes;
  final bool returnOnly;

  @override
  State<EnhanceScreen> createState() => _EnhanceScreenState();
}

class _EnhanceScreenState extends State<EnhanceScreen> {
  final EnhanceService _service = EnhanceService();
  EnhanceFilter _filter = EnhanceFilter.original;
  double _brightness = 0;
  double _contrast = 0;
  double _sharpness = 0;
  double _shadow = 0;
  bool _processing = false;

  Future<void> _continue() async {
    setState(() => _processing = true);
    try {
      final bytes = await compute(
        _applyEnhancement,
        (
          widget.rectifiedBytes.first,
          EnhanceSettings(
            filter: _filter,
            brightness: _brightness,
            contrast: _contrast,
            sharpness: _sharpness,
            shadow: _shadow,
          ),
        ),
      );
      if (!mounted) return;
      if (widget.returnOnly) {
        Navigator.of(context).pop(bytes);
        return;
      }
      final choice = await showExportChoiceSheet(context);
      if (choice == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExportScreen(
            title: _suggestedTitle(),
            imageBytes: [bytes],
            originalBytes: widget.originalBytes,
            initialChoice: choice,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  String _suggestedTitle() {
    final now = DateTime.now();
    return 'Scan ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enhance')),
      body: Column(
        children: [
          Expanded(
            child: ColoredBox(
              color: const Color(0xFF15171A),
              child: Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5,
                  child: Image.memory(widget.rectifiedBytes.first, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 98,
            child: ListView.separated(
              padding: const EdgeInsets.all(Spacing.sm),
              scrollDirection: Axis.horizontal,
              itemCount: EnhanceFilter.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: Spacing.xs),
              itemBuilder: (context, index) {
                final filter = EnhanceFilter.values[index];
                return ChoiceChip(
                  label: Text(_filterLabel(filter)),
                  selected: filter == _filter,
                  onSelected: (_) => setState(() => _filter = filter),
                );
              },
            ),
          ),
          _Slider(
            label: 'Brightness',
            value: _brightness,
            onChanged: (value) => setState(() => _brightness = value),
          ),
          _Slider(
            label: 'Contrast',
            value: _contrast,
            onChanged: (value) => setState(() => _contrast = value),
          ),
          _Slider(
            label: 'Sharpness',
            value: _sharpness,
            onChanged: (value) => setState(() => _sharpness = value),
          ),
          _Slider(
            label: 'Shadows',
            value: _shadow,
            onChanged: (value) => setState(() => _shadow = value),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _processing ? null : _continue,
                  icon: _processing
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continue'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _filterLabel(EnhanceFilter filter) => switch (filter) {
        EnhanceFilter.original => 'Original',
        EnhanceFilter.auto => 'Auto',
        EnhanceFilter.magicColor => 'Magic Color',
        EnhanceFilter.cleanBw => 'Clean B&W',
        EnhanceFilter.grayscale => 'Grayscale',
        EnhanceFilter.receipt => 'Receipt',
        EnhanceFilter.whiteboard => 'Whiteboard',
        EnhanceFilter.photo => 'Photo',
      };
}

Future<Uint8List> _applyEnhancement(
  (Uint8List, EnhanceSettings) input,
) {
  return const EnhanceService().apply(input.$1, input.$2);
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 86, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            min: -50,
            max: 50,
            divisions: 20,
            label: value.round().toString(),
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: 38, child: Text(value.round().toString())),
      ],
    );
  }
}

Future<ExportChoice?> showExportChoiceSheet(BuildContext context) {
  var choice = ExportChoice.pdf;
  var remember = true;
  return showModalBottomSheet<ExportChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                Spacing.lg, Spacing.sm, Spacing.lg, Spacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('What would you like to create?',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: Spacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: _OutputChoice(
                        icon: Icons.picture_as_pdf_rounded,
                        label: 'PDF',
                        selected: choice == ExportChoice.pdf,
                        onTap: () => setSheetState(() => choice = ExportChoice.pdf),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: _OutputChoice(
                        icon: Icons.image_rounded,
                        label: 'Image',
                        selected: choice == ExportChoice.image,
                        onTap: () => setSheetState(() => choice = ExportChoice.image),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: _OutputChoice(
                        icon: Icons.copy_all_rounded,
                        label: 'Both',
                        selected: choice == ExportChoice.both,
                        onTap: () => setSheetState(() => choice = ExportChoice.both),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remember my choice'),
                  value: remember,
                  onChanged: (value) => setSheetState(() => remember = value),
                ),
                const SizedBox(height: Spacing.sm),
                FilledButton(
                  onPressed: () => Navigator.pop(context, choice),
                  child: const Text('Continue'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _OutputChoice extends StatelessWidget {
  const _OutputChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          border: selected
              ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
              : null,
        ),
        child: Column(
          children: [
            Icon(icon, size: 34),
            const SizedBox(height: Spacing.xs),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
