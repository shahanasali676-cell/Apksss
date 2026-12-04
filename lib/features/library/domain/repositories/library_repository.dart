import '../entities/library_document.dart';

abstract interface class LibraryRepository {
  Future<List<LibraryDocument>> list();
  Future<void> save(LibraryDocument document);
  Future<void> delete(String id);
}
