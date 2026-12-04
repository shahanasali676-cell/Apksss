enum LibraryDocumentType { pdf, image }

class LibraryDocument {
  const LibraryDocument({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.type,
    required this.pageCount,
    required this.filePath,
    this.thumbnailPath,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final LibraryDocumentType type;
  final int pageCount;
  final String filePath;
  final String? thumbnailPath;

  LibraryDocument copyWith({String? title, String? filePath, String? thumbnailPath}) {
    return LibraryDocument(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      type: type,
      pageCount: pageCount,
      filePath: filePath ?? this.filePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'type': type.name,
        'pageCount': pageCount,
        'filePath': filePath,
        'thumbnailPath': thumbnailPath,
      };

  static LibraryDocument fromJson(Map<String, Object?> json) {
    return LibraryDocument(
      id: json['id']! as String,
      title: json['title']! as String,
      createdAt: DateTime.parse(json['createdAt']! as String),
      type: LibraryDocumentType.values.byName(json['type']! as String),
      pageCount: json['pageCount']! as int,
      filePath: json['filePath']! as String,
      thumbnailPath: json['thumbnailPath'] as String?,
    );
  }
}
