import 'dart:convert';
import 'dart:io';

import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Durable enablement state for side-loaded extension packages.
class ExtensionEnablementSnapshot {
  /// Creates an extension enablement snapshot.
  ExtensionEnablementSnapshot({required Iterable<String> disabledExtensionIds})
    : disabledExtensionIds = Set<String>.unmodifiable(disabledExtensionIds);

  /// Extension ids that are explicitly disabled by the host.
  final Set<String> disabledExtensionIds;

  /// Empty enablement state where all discovered extensions are enabled.
  static final ExtensionEnablementSnapshot empty = ExtensionEnablementSnapshot(
    disabledExtensionIds: const <String>[],
  );

  /// Returns a copy with one extension id enabled or disabled.
  ExtensionEnablementSnapshot withExtensionEnabled({
    required String extensionId,
    required bool isEnabled,
  }) {
    final Set<String> nextDisabledIds = <String>{...disabledExtensionIds};
    if (isEnabled) {
      nextDisabledIds.remove(extensionId);
    } else {
      nextDisabledIds.add(extensionId);
    }
    return ExtensionEnablementSnapshot(disabledExtensionIds: nextDisabledIds);
  }
}

/// Reads and writes extension enablement state.
abstract interface class ExtensionEnablementStore {
  /// Loads persisted extension enablement state.
  ExtensionEnablementSnapshot load();

  /// Persists extension enablement state.
  void save(ExtensionEnablementSnapshot snapshot);
}

/// In-memory enablement store used by tests and embedders.
class MemoryExtensionEnablementStore implements ExtensionEnablementStore {
  /// Creates an in-memory enablement store.
  MemoryExtensionEnablementStore({ExtensionEnablementSnapshot? initialSnapshot})
    : _snapshot = initialSnapshot ?? ExtensionEnablementSnapshot.empty;

  ExtensionEnablementSnapshot _snapshot;

  @override
  ExtensionEnablementSnapshot load() {
    return _snapshot;
  }

  @override
  void save(ExtensionEnablementSnapshot snapshot) {
    _snapshot = snapshot;
  }
}

/// Local JSON file implementation for extension enablement state.
class FileExtensionEnablementStore implements ExtensionEnablementStore {
  /// Creates a file-backed extension enablement store.
  const FileExtensionEnablementStore({required this.filePath});

  /// Absolute or project-relative store file path.
  final String filePath;

  @override
  ExtensionEnablementSnapshot load() {
    final File file = File(filePath);
    if (!file.existsSync()) {
      return ExtensionEnablementSnapshot.empty;
    }
    try {
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) {
        return ExtensionEnablementSnapshot.empty;
      }
      final Object? disabledIds = decoded['disabledExtensionIds'];
      if (disabledIds is! List) {
        return ExtensionEnablementSnapshot.empty;
      }
      return ExtensionEnablementSnapshot(
        disabledExtensionIds: <String>[
          for (final Object? id in disabledIds)
            if (id is String && isStableExtensionIdentifier(id)) id,
        ],
      );
    } on FormatException {
      return ExtensionEnablementSnapshot.empty;
    } on FileSystemException {
      return ExtensionEnablementSnapshot.empty;
    }
  }

  @override
  void save(ExtensionEnablementSnapshot snapshot) {
    final File file = File(filePath);
    file.parent.createSync(recursive: true);
    final File temporaryFile = File('$filePath.tmp');
    temporaryFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'schemaVersion': 1,
        'disabledExtensionIds': snapshot.disabledExtensionIds.toList()..sort(),
      }),
    );
    if (file.existsSync()) {
      file.deleteSync();
    }
    temporaryFile.renameSync(filePath);
  }
}
