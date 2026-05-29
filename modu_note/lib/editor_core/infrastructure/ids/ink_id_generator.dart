/// Generates stable identifiers for persisted ink-core objects.
abstract interface class InkIdGenerator {
  /// Generates a new note document identifier.
  String newDocumentId();

  /// Generates a new page identifier for the given document.
  String newPageId({required String documentId});

  /// Generates a new stroke identifier for the given page.
  String newStrokeId({required String documentId, required String pageId});
}

/// Timestamp-backed identifier generator for the ink-core MVP.
class TimestampInkIdGenerator implements InkIdGenerator {
  /// Creates a timestamp-backed identifier generator.
  TimestampInkIdGenerator({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  int _counter = 0;

  @override
  String newDocumentId() {
    return _nextId(prefix: 'document');
  }

  @override
  String newPageId({required String documentId}) {
    return _nextId(prefix: 'page');
  }

  @override
  String newStrokeId({required String documentId, required String pageId}) {
    return _nextId(prefix: 'stroke');
  }

  String _nextId({required String prefix}) {
    _counter += 1;
    return '$prefix-${_now().microsecondsSinceEpoch}-$_counter';
  }
}
