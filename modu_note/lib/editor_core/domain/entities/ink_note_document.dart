import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_object_type.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';

/// Persisted top-level note document used by the ink-core MVP.
class InkNoteDocument {
  /// Creates a note document snapshot.
  InkNoteDocument({
    required this.id,
    required this.schemaVersion,
    required List<InkPage> pages,
    this.objectType = InkObjectType.document,
    Map<String, String> metadata = const <String, String>{},
  }) : pages = List<InkPage>.unmodifiable(pages),
       metadata = Map<String, String>.unmodifiable(metadata);

  /// Creates an empty note document with one blank page.
  factory InkNoteDocument.empty({
    required String documentId,
    required String firstPageId,
    int schemaVersion = 1,
  }) {
    return InkNoteDocument(
      id: documentId,
      schemaVersion: schemaVersion,
      pages: <InkPage>[InkPage(id: firstPageId, strokes: const <InkStroke>[])],
      metadata: const <String, String>{},
    );
  }

  /// Stable document identifier.
  final String id;

  /// Persisted object type marker.
  final InkObjectType objectType;

  /// Schema version for future migrations.
  final int schemaVersion;

  /// Ordered pages stored inside the document.
  final List<InkPage> pages;

  /// Persisted document metadata fields.
  final Map<String, String> metadata;

  /// Returns the first page used by the blank-note MVP.
  InkPage get firstPage {
    return pages.first;
  }

  /// Returns a document with one page replaced by identifier.
  InkNoteDocument replacePage(InkPage page) {
    final List<InkPage> nextPages = pages
        .map((InkPage existingPage) {
          if (existingPage.id == page.id) {
            return page;
          }
          return existingPage;
        })
        .toList(growable: false);

    return InkNoteDocument(
      id: id,
      objectType: objectType,
      schemaVersion: schemaVersion,
      pages: nextPages,
      metadata: metadata,
    );
  }

  /// Returns a document with replaced pages.
  InkNoteDocument replacePages(List<InkPage> nextPages) {
    return InkNoteDocument(
      id: id,
      objectType: objectType,
      schemaVersion: schemaVersion,
      pages: nextPages,
      metadata: metadata,
    );
  }

  /// Returns a document with updated metadata.
  InkNoteDocument replaceMetadata(Map<String, String> nextMetadata) {
    return InkNoteDocument(
      id: id,
      objectType: objectType,
      schemaVersion: schemaVersion,
      pages: pages,
      metadata: nextMetadata,
    );
  }

  /// Converts the document into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'id': id,
      'objectType': objectType.toJsonValue(),
      'schemaVersion': schemaVersion,
      'pages': pages.map((InkPage page) => page.toJson()).toList(),
      'metadata': metadata,
    };
  }

  /// Restores a note document from a JSON payload.
  factory InkNoteDocument.fromJson(JsonMap json) {
    final List<InkPage> pages = jsonList(
      json['pages'],
    ).map((Object? value) => InkPage.fromJson(jsonMap(value))).toList();

    return InkNoteDocument(
      id: jsonString(json['id']),
      objectType: inkObjectTypeFromJson(json['objectType']),
      schemaVersion: jsonInt(json['schemaVersion']),
      pages: pages,
      metadata: json['metadata'] == null
          ? const <String, String>{}
          : Map<String, String>.from(jsonMap(json['metadata'])),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkNoteDocument &&
        other.id == id &&
        other.objectType == objectType &&
        other.schemaVersion == schemaVersion &&
        _listEquals<InkPage>(other.pages, pages) &&
        _mapEquals<String, String>(other.metadata, metadata);
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      objectType,
      schemaVersion,
      Object.hashAll(pages),
      Object.hashAllUnordered(metadata.entries),
    );
  }
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (int index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

bool _mapEquals<T, U>(Map<T, U> left, Map<T, U> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (final MapEntry<T, U> entry in left.entries) {
    if (!right.containsKey(entry.key) || right[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
