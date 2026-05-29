/// Generates stable runtime identifiers for library-layer entities.
abstract class LibraryIdGenerator {
  /// Creates a new folder identifier.
  String newFolderId();

  /// Creates a new note identifier.
  String newNoteId();
}

/// Runtime identifier generator that emits UUID-like local identifiers.
class RuntimeLibraryIdGenerator implements LibraryIdGenerator {
  /// Creates a runtime library identifier generator.
  RuntimeLibraryIdGenerator({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  int _sequence = 0;

  @override
  String newFolderId() {
    return _buildId(prefix: 'folder');
  }

  @override
  String newNoteId() {
    return _buildId(prefix: 'note');
  }

  String _buildId({required String prefix}) {
    _sequence += 1;
    final int micros = _now().microsecondsSinceEpoch;
    final String timestampHex = micros.toRadixString(16).padLeft(16, '0');
    final String sequenceHex = _sequence.toRadixString(16).padLeft(16, '0');

    return '$prefix-'
        '${timestampHex.substring(0, 8)}-'
        '${timestampHex.substring(8, 12)}-'
        '${sequenceHex.substring(0, 4)}-'
        '${sequenceHex.substring(4, 8)}-'
        '${sequenceHex.substring(8)}';
  }
}
