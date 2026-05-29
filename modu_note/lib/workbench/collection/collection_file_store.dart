import 'dart:convert';
import 'dart:io';

import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_path_policy.dart';

/// Type of one file-store entry.
enum CollectionFileStoreEntryType {
  /// Regular file entry.
  file,

  /// Directory entry.
  directory,

  /// Symlink or link entry that should not be followed by default.
  symlink,
}

/// One listed entry inside a Collection file store.
class CollectionFileStoreEntry {
  /// Creates a file-store entry.
  const CollectionFileStoreEntry({
    required this.relativePath,
    required this.type,
    this.byteSize,
  });

  /// Collection-relative path for the entry.
  final CollectionRelativePath relativePath;

  /// File-store entry type.
  final CollectionFileStoreEntryType type;

  /// Byte size for regular files when known.
  final int? byteSize;
}

/// Receives redacted diagnostics from Collection storage components.
abstract class CollectionDiagnosticsSink {
  /// Records one diagnostic.
  void record(CollectionDiagnostic diagnostic);
}

/// No-op diagnostics sink for tests and callers that do not need diagnostics.
class NoopCollectionDiagnosticsSink implements CollectionDiagnosticsSink {
  /// Creates a no-op diagnostics sink.
  const NoopCollectionDiagnosticsSink();

  @override
  void record(CollectionDiagnostic diagnostic) {}
}

/// Atomic text writer used by durable Collection files.
abstract class CollectionAtomicWriter {
  /// Writes text to a target file through a recoverable atomic write policy.
  Future<void> writeText(
    File target,
    String contents, {
    bool keepBackup = false,
  });

  /// Recovers text from the newest valid target, temp sibling, or backup.
  Future<String?> recoverText(
    File target, {
    required bool Function(String contents) isValid,
  });
}

/// Local filesystem implementation of the Collection atomic writer.
class LocalCollectionAtomicWriter implements CollectionAtomicWriter {
  /// Creates a local atomic writer.
  const LocalCollectionAtomicWriter();

  @override
  Future<void> writeText(
    File target,
    String contents, {
    bool keepBackup = false,
  }) async {
    await target.parent.create(recursive: true);
    final String tempPath =
        '${target.path}.tmp.${DateTime.now().microsecondsSinceEpoch}';
    final File tempFile = File(tempPath);

    try {
      final RandomAccessFile writer = await tempFile.open(mode: FileMode.write);
      try {
        await writer.writeString(contents, encoding: utf8);
        await writer.flush();
      } finally {
        await writer.close();
      }

      if (keepBackup && await target.exists()) {
        await target.copy(_backupPath(target));
      }
      if (await target.exists()) {
        await target.delete();
      }
      await tempFile.rename(target.path);
    } catch (_) {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      rethrow;
    }
  }

  @override
  Future<String?> recoverText(
    File target, {
    required bool Function(String contents) isValid,
  }) async {
    final List<_RecoveryCandidate> validCandidates = <_RecoveryCandidate>[];
    for (final File candidate in await _recoveryCandidates(target)) {
      if (!await candidate.exists()) {
        continue;
      }
      final String contents = await candidate.readAsString();
      if (!isValid(contents)) {
        continue;
      }
      validCandidates.add(
        _RecoveryCandidate(
          file: candidate,
          contents: contents,
          modifiedAt: await candidate.lastModified(),
        ),
      );
    }

    if (validCandidates.isEmpty) {
      return null;
    }

    validCandidates.sort((_RecoveryCandidate left, _RecoveryCandidate right) {
      return right.modifiedAt.compareTo(left.modifiedAt);
    });
    final _RecoveryCandidate newest = validCandidates.first;
    if (newest.file.absolute.path != target.absolute.path) {
      await writeText(target, newest.contents);
    }
    return newest.contents;
  }

  String _backupPath(File target) {
    return '${target.path}.bak';
  }

  Future<List<File>> _recoveryCandidates(File target) async {
    final List<File> candidates = <File>[target, File(_backupPath(target))];
    if (!await target.parent.exists()) {
      return candidates;
    }
    final String tempPrefix = '${target.path}.tmp.';
    await for (final FileSystemEntity entity in target.parent.list(
      followLinks: false,
    )) {
      if (entity is File && entity.path.startsWith(tempPrefix)) {
        candidates.add(entity);
      }
    }
    return candidates;
  }
}

class _RecoveryCandidate {
  const _RecoveryCandidate({
    required this.file,
    required this.contents,
    required this.modifiedAt,
  });

  final File file;
  final String contents;
  final DateTime modifiedAt;
}

/// File store abstraction used by Collection repositories.
abstract class CollectionFileStore {
  /// Returns whether an entry exists.
  Future<bool> exists(CollectionRelativePath path);

  /// Creates a directory.
  Future<void> createDirectory(CollectionRelativePath path);

  /// Reads a UTF-8 text file.
  Future<String> readText(CollectionRelativePath path);

  /// Writes a UTF-8 text file through the atomic writer.
  Future<void> writeTextAtomic(
    CollectionRelativePath path,
    String contents, {
    bool keepBackup = false,
  });

  /// Lists entries under a directory.
  Future<List<CollectionFileStoreEntry>> list(
    CollectionRelativePath path, {
    bool recursive = false,
  });
}

/// Local filesystem implementation of a Collection file store.
class LocalCollectionFileStore implements CollectionFileStore {
  /// Creates a local Collection file store rooted at [root].
  LocalCollectionFileStore({
    required Directory root,
    CollectionPathPolicy pathPolicy = const CollectionPathPolicy(),
    CollectionAtomicWriter atomicWriter = const LocalCollectionAtomicWriter(),
  }) : _root = root.absolute,
       _pathPolicy = pathPolicy,
       _atomicWriter = atomicWriter;

  final Directory _root;
  final CollectionPathPolicy _pathPolicy;
  final CollectionAtomicWriter _atomicWriter;

  @override
  Future<bool> exists(CollectionRelativePath path) async {
    final FileSystemEntityType type = await FileSystemEntity.type(
      _resolvePath(path),
      followLinks: false,
    );
    return type != FileSystemEntityType.notFound;
  }

  @override
  Future<void> createDirectory(CollectionRelativePath path) async {
    final Directory directory = Directory(_resolvePath(path));
    await directory.create(recursive: true);
  }

  @override
  Future<String> readText(CollectionRelativePath path) async {
    final File file = File(_resolvePath(path));
    return file.readAsString();
  }

  @override
  Future<void> writeTextAtomic(
    CollectionRelativePath path,
    String contents, {
    bool keepBackup = false,
  }) async {
    final File file = File(_resolvePath(path));
    await _atomicWriter.writeText(file, contents, keepBackup: keepBackup);
  }

  @override
  Future<List<CollectionFileStoreEntry>> list(
    CollectionRelativePath path, {
    bool recursive = false,
  }) async {
    final Directory directory = Directory(_resolvePath(path));
    final List<CollectionFileStoreEntry> entries = <CollectionFileStoreEntry>[];
    await for (final FileSystemEntity entity in directory.list(
      recursive: recursive,
      followLinks: false,
    )) {
      final CollectionRelativePath relativePath = _relativePathFor(entity);
      entries.add(
        CollectionFileStoreEntry(
          relativePath: relativePath,
          type: _entryType(entity),
          byteSize: entity is File ? await entity.length() : null,
        ),
      );
    }
    return entries;
  }

  String _resolvePath(CollectionRelativePath path) {
    final String resolved = <String>[
      _root.path,
      ...path.segments,
    ].join(Platform.pathSeparator);
    final String normalizedRoot = '${_root.path}${Platform.pathSeparator}';
    if (resolved != _root.path && !resolved.startsWith(normalizedRoot)) {
      throw CollectionPathException(
        code: 'path-escape',
        message: 'Resolved path escapes the Collection root.',
        path: path.value,
      );
    }
    return resolved;
  }

  CollectionRelativePath _relativePathFor(FileSystemEntity entity) {
    final String rootPrefix = '${_root.path}${Platform.pathSeparator}';
    if (!entity.absolute.path.startsWith(rootPrefix)) {
      throw const CollectionPathException(
        code: 'path-escape',
        message: 'Listed entity escapes the Collection root.',
      );
    }
    final String rawRelativePath = entity.absolute.path.substring(
      rootPrefix.length,
    );
    return _pathPolicy.validateRelativePath(
      rawRelativePath,
      allowMetadataPath: true,
    );
  }

  CollectionFileStoreEntryType _entryType(FileSystemEntity entity) {
    if (entity is Link) {
      return CollectionFileStoreEntryType.symlink;
    }
    if (entity is Directory) {
      return CollectionFileStoreEntryType.directory;
    }
    return CollectionFileStoreEntryType.file;
  }
}
