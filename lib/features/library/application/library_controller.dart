import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/drift_library_repository.dart';
import '../domain/entities/library_document.dart';
import '../domain/repositories/library_repository.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => DriftLibraryRepository(),
);

final libraryControllerProvider = AsyncNotifierProvider<LibraryController,
    List<LibraryDocument>>(LibraryController.new);

class LibraryController extends AsyncNotifier<List<LibraryDocument>> {
  LibraryRepository get _repository => ref.read(libraryRepositoryProvider);

  @override
  Future<List<LibraryDocument>> build() => _repository.list();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.list);
  }

  Future<void> add(LibraryDocument document) async {
    await _repository.save(document);
    state = AsyncData(await _repository.list());
  }

  Future<void> remove(String id) async {
    await _repository.delete(id);
    state = AsyncData(await _repository.list());
  }
}
