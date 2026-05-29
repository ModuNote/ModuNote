/// Error raised when a path cannot be used inside a Collection root.
class CollectionPathException implements Exception {
  /// Creates a Collection path exception.
  const CollectionPathException({
    required this.code,
    required this.message,
    this.path,
  });

  /// Stable path-policy error code.
  final String code;

  /// Human-readable developer message.
  final String message;

  /// Redacted or Collection-relative path, when safe to expose.
  final String? path;

  @override
  String toString() {
    return 'CollectionPathException($code, $message)';
  }
}

/// Validated Collection-relative path.
class CollectionRelativePath {
  /// Creates a validated Collection-relative path from normalized segments.
  CollectionRelativePath.fromSegments(List<String> segments)
    : segments = List<String>.unmodifiable(segments),
      value = segments.join('/') {
    if (segments.isEmpty) {
      throw const CollectionPathException(
        code: 'empty-path',
        message: 'Collection-relative path cannot be empty.',
      );
    }
  }

  /// Normalized path string using `/` separators.
  final String value;

  /// Normalized path segments.
  final List<String> segments;

  /// Returns the last path segment.
  String get basename {
    return segments.last;
  }

  /// Returns whether this path is under the root metadata directory.
  bool get isMetadataPath {
    return segments.first == CollectionPathPolicy.metadataDirectoryName;
  }

  @override
  String toString() {
    return value;
  }

  @override
  bool operator ==(Object other) {
    return other is CollectionRelativePath && other.value == value;
  }

  @override
  int get hashCode {
    return value.hashCode;
  }
}

/// Validates Collection-relative paths and allocates safe filenames.
class CollectionPathPolicy {
  /// Creates a Collection path policy.
  const CollectionPathPolicy();

  /// Hidden metadata directory reserved under each Collection root.
  static const String metadataDirectoryName = '.modu_note';

  static const Set<String> _reservedWindowsNames = <String>{
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };

  /// Validates and normalizes a Collection-relative path.
  CollectionRelativePath validateRelativePath(
    String rawPath, {
    bool allowMetadataPath = false,
  }) {
    final String normalizedSeparators = rawPath.replaceAll('\\', '/').trim();
    if (normalizedSeparators.isEmpty) {
      throw CollectionPathException(
        code: 'empty-path',
        message: 'Path cannot be empty.',
        path: rawPath,
      );
    }
    if (_isAbsolutePath(normalizedSeparators)) {
      throw CollectionPathException(
        code: 'absolute-path',
        message: 'Absolute paths are not allowed.',
        path: _redact(rawPath),
      );
    }
    _rejectControlCharacters(normalizedSeparators);

    final List<String> segments = normalizedSeparators.split('/');
    for (final String segment in segments) {
      _validateSegment(segment);
    }

    if (!allowMetadataPath && segments.first == metadataDirectoryName) {
      throw CollectionPathException(
        code: 'metadata-path',
        message: 'Metadata paths are reserved for internal writers.',
        path: metadataDirectoryName,
      );
    }

    return CollectionRelativePath.fromSegments(segments);
  }

  /// Allocates a safe filename from a user-visible title.
  String allocateSafeFilename({
    required String title,
    required Set<String> existingNames,
    String extension = '',
  }) {
    final String normalizedExtension = _normalizeExtension(extension);
    final String baseName = _safeBaseName(title);
    String candidate = '$baseName$normalizedExtension';
    int suffix = 2;

    while (_containsName(existingNames, candidate)) {
      candidate = '$baseName ($suffix)$normalizedExtension';
      suffix += 1;
    }
    return candidate;
  }

  bool _containsName(Set<String> existingNames, String candidate) {
    final String lowerCandidate = candidate.toLowerCase();
    return existingNames.any(
      (String name) => name.toLowerCase() == lowerCandidate,
    );
  }

  String _safeBaseName(String title) {
    final String replaced = title
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
    String baseName = replaced.isEmpty ? 'Untitled' : replaced;
    if (baseName.length > 120) {
      baseName = baseName.substring(0, 120).trimRight();
    }
    if (_isReservedName(baseName)) {
      return '${baseName}_';
    }
    return baseName;
  }

  String _normalizeExtension(String extension) {
    if (extension.isEmpty) {
      return '';
    }
    final String withDot = extension.startsWith('.')
        ? extension
        : '.$extension';
    _rejectControlCharacters(withDot);
    if (withDot.contains('/') || withDot.contains('\\')) {
      throw const CollectionPathException(
        code: 'invalid-extension',
        message: 'Extension cannot contain path separators.',
      );
    }
    return withDot;
  }

  void _validateSegment(String segment) {
    if (segment.isEmpty || segment == '.' || segment == '..') {
      throw CollectionPathException(
        code: 'invalid-segment',
        message: 'Path contains an invalid segment.',
        path: segment,
      );
    }
    if (segment.endsWith(' ') || segment.endsWith('.')) {
      throw CollectionPathException(
        code: 'invalid-segment',
        message: 'Path segment cannot end with a space or dot.',
        path: segment,
      );
    }
    if (_isReservedName(segment)) {
      throw CollectionPathException(
        code: 'reserved-name',
        message: 'Path segment uses a platform-reserved name.',
        path: segment,
      );
    }
  }

  bool _isReservedName(String segment) {
    final String nameOnly = segment.split('.').first.toUpperCase();
    return _reservedWindowsNames.contains(nameOnly);
  }

  bool _isAbsolutePath(String path) {
    return path.startsWith('/') || RegExp(r'^[A-Za-z]:/').hasMatch(path);
  }

  void _rejectControlCharacters(String value) {
    for (final int codeUnit in value.codeUnits) {
      if (codeUnit < 32 || codeUnit == 127) {
        throw const CollectionPathException(
          code: 'control-character',
          message: 'Path contains a control character.',
        );
      }
    }
  }

  String _redact(String path) {
    if (path.isEmpty) {
      return '';
    }
    return '<absolute-path>';
  }
}
