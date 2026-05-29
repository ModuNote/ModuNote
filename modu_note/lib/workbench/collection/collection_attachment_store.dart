import 'dart:io';
import 'dart:typed_data';

import 'package:modu_note/workbench/collection/collection_models.dart';

/// Error raised when a Collection attachment cannot be stored safely.
class CollectionAttachmentException implements Exception {
  /// Creates an attachment-store exception.
  const CollectionAttachmentException({
    required this.code,
    required this.message,
  });

  /// Stable attachment error code.
  final String code;

  /// Developer-readable failure description.
  final String message;

  @override
  String toString() {
    return 'CollectionAttachmentException($code, $message)';
  }
}

/// Stores binary assets under a Collection-relative attachment tree.
abstract class CollectionAttachmentStore {
  /// Imports bytes and returns the `.mnote` attachment reference to persist.
  Future<CollectionAttachmentReference> importBytes({
    required Uint8List bytes,
    required String originalFilename,
    required String mimeType,
  });

  /// Deletes assets that are not referenced by live notes or trash metadata.
  Future<List<String>> cleanupUnreferencedAssets({
    required Set<String> referencedAssetIds,
  });
}

/// Local filesystem implementation of attachment storage.
class LocalCollectionAttachmentStore implements CollectionAttachmentStore {
  /// Creates a local attachment store rooted at [root].
  LocalCollectionAttachmentStore({
    required Directory root,
    int maxAttachmentBytes = 50 * 1024 * 1024,
    String Function()? assetIdGenerator,
  }) : _root = root.absolute,
       _maxAttachmentBytes = maxAttachmentBytes,
       _assetIdGenerator = assetIdGenerator ?? _defaultAssetId;

  final Directory _root;
  final int _maxAttachmentBytes;
  final String Function() _assetIdGenerator;

  @override
  Future<CollectionAttachmentReference> importBytes({
    required Uint8List bytes,
    required String originalFilename,
    required String mimeType,
  }) async {
    if (bytes.lengthInBytes > _maxAttachmentBytes) {
      throw CollectionAttachmentException(
        code: 'attachment-too-large',
        message: 'Attachment exceeds the configured size limit.',
      );
    }

    final String assetId = _safeAssetId(_assetIdGenerator());
    final String extension = _safeExtension(originalFilename);
    final String mimeGroup = _safeMimeGroup(mimeType);
    final String relativePath = '_attachments/$mimeGroup/$assetId$extension';
    final File target = _fileForRelativePath(relativePath);
    await _writeBytesAtomically(target, bytes);

    return CollectionAttachmentReference(
      assetId: assetId,
      relativePath: relativePath,
      mimeType: mimeType,
      byteSize: bytes.lengthInBytes,
    );
  }

  @override
  Future<List<String>> cleanupUnreferencedAssets({
    required Set<String> referencedAssetIds,
  }) async {
    final Directory attachmentsRoot = Directory(
      _joinSystemPath(<String>[_root.path, '_attachments']),
    );
    if (!await attachmentsRoot.exists()) {
      return const <String>[];
    }

    final List<String> deletedAssetIds = <String>[];
    final List<Directory> visitedDirectories = <Directory>[];
    await for (final FileSystemEntity entity in attachmentsRoot.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is Directory) {
        visitedDirectories.add(entity);
        continue;
      }
      if (entity is! File) {
        continue;
      }
      final String assetId = _assetIdFromFilename(_basename(entity.path));
      if (referencedAssetIds.contains(assetId)) {
        continue;
      }
      await entity.delete();
      deletedAssetIds.add(assetId);
    }

    visitedDirectories.sort((Directory left, Directory right) {
      return right.path.length.compareTo(left.path.length);
    });
    for (final Directory directory in visitedDirectories) {
      if (await _isDirectoryEmpty(directory)) {
        await directory.delete();
      }
    }
    return deletedAssetIds;
  }

  Future<void> _writeBytesAtomically(File target, Uint8List bytes) async {
    await target.parent.create(recursive: true);
    final File tempFile = File(
      '${target.path}.tmp.${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      final RandomAccessFile writer = await tempFile.open(mode: FileMode.write);
      try {
        await writer.writeFrom(bytes);
        await writer.flush();
      } finally {
        await writer.close();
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

  File _fileForRelativePath(String relativePath) {
    return File(
      _joinSystemPath(<String>[_root.path, ...relativePath.split('/')]),
    );
  }

  Future<bool> _isDirectoryEmpty(Directory directory) async {
    await for (final FileSystemEntity _ in directory.list(followLinks: false)) {
      return false;
    }
    return true;
  }
}

String _defaultAssetId() {
  return 'asset-${DateTime.now().microsecondsSinceEpoch}';
}

String _safeAssetId(String value) {
  final String sanitized = value
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-')
      .replaceAll(RegExp('-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  if (sanitized.isEmpty) {
    throw const CollectionAttachmentException(
      code: 'invalid-asset-id',
      message: 'Attachment asset ID cannot be empty.',
    );
  }
  return sanitized;
}

String _safeExtension(String filename) {
  final String basename = _basename(filename);
  final int index = basename.lastIndexOf('.');
  if (index < 0 || index == basename.length - 1) {
    return '';
  }
  final String extension = basename.substring(index).toLowerCase();
  if (extension.contains('/') ||
      extension.contains('\\') ||
      RegExp(r'[\x00-\x1F]').hasMatch(extension)) {
    return '';
  }
  return extension.length > 16 ? '' : extension;
}

String _safeMimeGroup(String mimeType) {
  final String group = mimeType.split('/').first.toLowerCase();
  final String sanitized = group.replaceAll(RegExp(r'[^a-z0-9_-]'), '-');
  if (sanitized.isEmpty) {
    return 'application';
  }
  return sanitized;
}

String _assetIdFromFilename(String filename) {
  final int index = filename.lastIndexOf('.');
  if (index <= 0) {
    return filename;
  }
  return filename.substring(0, index);
}

String _basename(String path) {
  final String normalized = path.replaceAll('\\', '/');
  final List<String> segments = normalized.split('/');
  return segments.lastWhere((String segment) => segment.isNotEmpty);
}

String _joinSystemPath(List<String> segments) {
  return segments.join(Platform.pathSeparator);
}
