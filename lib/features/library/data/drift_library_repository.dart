import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../domain/entities/library_document.dart';
import '../domain/repositories/library_repository.dart';

/// SQLite metadata index implemented with Drift's native executor.
///
/// The hand-written SQL keeps this Phase 1 repository small while preserving
/// the typed repository boundary. Query result mapping remains immutable.
class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository({Future<Directory> Function()? rootProvider})
      : _rootProvider = rootProvider ?? _defaultRoot;

  final Future<Directory> Function() _rootProvider;
  Future<QueryExecutor>? _executor;

  static Future<Directory> _defaultRoot() async {
    final directory = await getApplicationSupportDirectory();
    return Directory(path.join(directory.path, 'ScanPro'));
  }

  Future<QueryExecutor> _database() async {
    final existing = _executor;
    if (existing != null) return existing;
    final root = await _rootProvider();
    await root.create(recursive: true);
    final file = File(path.join(root.path, 'library.sqlite'));
    final executor = NativeDatabase.createInBackground(file);
    await executor.runCustom('''
      CREATE TABLE IF NOT EXISTS documents (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        type TEXT NOT NULL,
        page_count INTEGER NOT NULL,
        file_path TEXT NOT NULL,
        thumbnail_path TEXT
      )
    ''');
    await executor.runCustom(
      'CREATE INDEX IF NOT EXISTS documents_created_at ON documents(created_at DESC)',
    );
    _executor = executor;
    return executor;
  }

  @override
  Future<List<LibraryDocument>> list() async {
    final executor = await _database();
    final rows = await executor.runSelect(
      'SELECT id, title, created_at, type, page_count, file_path, thumbnail_path '
      'FROM documents ORDER BY created_at DESC',
      const [],
    );
    return rows.map((row) {
      return LibraryDocument(
        id: row['id']! as String,
        title: row['title']! as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row['created_at']! as int,
        ),
        type: LibraryDocumentType.values.byName(row['type']! as String),
        pageCount: row['page_count']! as int,
        filePath: row['file_path']! as String,
        thumbnailPath: row['thumbnail_path'] as String?,
      );
    }).toList();
  }

  @override
  Future<void> save(LibraryDocument document) async {
    final executor = await _database();
    await executor.runInsert(
      'INSERT OR REPLACE INTO documents '
      '(id, title, created_at, type, page_count, file_path, thumbnail_path) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        document.id,
        document.title,
        document.createdAt.millisecondsSinceEpoch,
        document.type.name,
        document.pageCount,
        document.filePath,
        document.thumbnailPath,
      ],
    );
  }

  @override
  Future<void> delete(String id) async {
    final executor = await _database();
    await executor.runCustom('DELETE FROM documents WHERE id = ?', [id]);
  }
}
