import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/spacing/spacing.dart';
import '../application/library_controller.dart';
import '../domain/entities/library_document.dart';
import '../../scan/presentation/camera/camera_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;
  bool _grid = true;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final documents = ref.watch(libraryControllerProvider).valueOrNull ?? const [];
    final filtered = documents.where((document) {
      return _query.isEmpty || document.title.toLowerCase().contains(_query.toLowerCase());
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('ScanPro'),
        actions: [
          IconButton(
            tooltip: _grid ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _grid = !_grid),
            icon: Icon(_grid ? Icons.view_list_rounded : Icons.grid_view_rounded),
          ),
          const SizedBox(width: Spacing.xs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Spacing.md, Spacing.sm, Spacing.md, Spacing.md),
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Search documents',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            Expanded(
              child: _selectedIndex == 0
                  ? _DocumentCollection(documents: filtered, grid: _grid)
                  : _Placeholder(
                      title: switch (_selectedIndex) {
                        1 => 'PDF & image tools',
                        3 => 'Recent documents',
                        _ => 'Settings',
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CameraScreen()),
            );
          } else {
            setState(() => _selectedIndex = index);
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder_outlined), label: 'Files'),
          NavigationDestination(icon: Icon(Icons.build_outlined), label: 'Tools'),
          NavigationDestination(
            icon: Icon(Icons.document_scanner_rounded),
            selectedIcon: Icon(Icons.document_scanner_rounded),
            label: 'Scan',
          ),
          NavigationDestination(icon: Icon(Icons.history_rounded), label: 'Recent'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}

class _DocumentCollection extends StatelessWidget {
  const _DocumentCollection({required this.documents, required this.grid});

  final List<LibraryDocument> documents;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    if (documents.isEmpty) {
      return const _EmptyLibrary();
    }
    if (grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(Spacing.md, 0, Spacing.md, 96),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: Spacing.sm,
          crossAxisSpacing: Spacing.sm,
          childAspectRatio: 0.76,
        ),
        itemCount: documents.length,
        itemBuilder: (context, index) => _DocumentCard(document: documents[index]),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 0, Spacing.md, 96),
      itemCount: documents.length,
      separatorBuilder: (_, __) => const SizedBox(height: Spacing.xs),
      itemBuilder: (context, index) => _DocumentCard(document: documents[index]),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.document});

  final LibraryDocument document;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 92,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: color.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  document.type == LibraryDocumentType.pdf
                      ? Icons.picture_as_pdf_rounded
                      : Icons.image_rounded,
                  size: 40,
                  color: color.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: Spacing.sm),
              Text(
                document.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: Spacing.xxs),
              Text('${document.pageCount} page(s)'),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.document_scanner_outlined,
                size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: Spacing.md),
            Text('Scan your first document',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: Spacing.xs),
            const Text(
              'Capture a page and ScanPro will find its edges and clean it up.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
    );
  }
}
