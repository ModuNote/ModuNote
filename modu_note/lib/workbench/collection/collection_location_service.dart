import 'dart:io';

import 'package:modu_note/workbench/collection/collection_models.dart';

/// Stable platform family used for Collection location decisions.
enum CollectionPlatformFamily {
  /// macOS desktop.
  macos,

  /// Windows desktop.
  windows,

  /// Linux desktop.
  linux,

  /// Android mobile.
  android,

  /// iOS or iPadOS mobile.
  ios,

  /// Web builds.
  web,
}

/// Error raised when a Collection location cannot be resolved safely.
class CollectionLocationException implements Exception {
  /// Creates a Collection location exception.
  const CollectionLocationException({
    required this.code,
    required this.message,
  });

  /// Stable error code used by tests and UI diagnostics.
  final String code;

  /// Redacted user-facing failure message.
  final String message;

  @override
  String toString() {
    return 'CollectionLocationException($code, $message)';
  }
}

/// Capability decision for one platform's local Collection surfaces.
class CollectionLocationDecision {
  /// Creates a platform location decision.
  const CollectionLocationDecision({
    required this.platform,
    required this.defaultKind,
    required this.supportsDesktopFolderSelection,
    required this.supportsAndroidSharedStorage,
    required this.requiresGrantPersistenceVerification,
    required this.sharedStorageFeatureReady,
  });

  /// Platform family this decision applies to.
  final CollectionPlatformFamily platform;

  /// Location kind used for default local Collections.
  final CollectionLocationKind defaultKind;

  /// Whether normal user-selected folders can be opened or created.
  final bool supportsDesktopFolderSelection;

  /// Whether Android document-tree shared storage is conceptually supported.
  final bool supportsAndroidSharedStorage;

  /// Whether manual device verification is required before release.
  final bool requiresGrantPersistenceVerification;

  /// Whether shared-storage roots are enabled in this build.
  final bool sharedStorageFeatureReady;
}

/// Resolves platform-specific Collection root locations.
abstract class CollectionLocationService {
  /// Returns the default app-managed local Collection location.
  Future<CollectionLocationRef> defaultLocalCollectionLocation();

  /// Creates a Collection at a user-selected desktop folder.
  Future<CollectionLocationRef> createCollectionAtDirectory(Directory root);

  /// Opens an existing user-selected desktop Collection folder.
  Future<CollectionLocationRef> openCollectionAtDirectory(Directory root);

  /// Resolves a persisted Android document-tree grant.
  Future<CollectionLocationRef> openAndroidDocumentTree({
    required String persistedTreeUri,
  });

  /// Returns platform capability decisions for storage UI.
  CollectionLocationDecision locationDecision();
}

/// Desktop-oriented local location service backed by a directory path.
class LocalCollectionLocationService implements CollectionLocationService {
  /// Creates a local Collection location service.
  const LocalCollectionLocationService({
    required this.root,
    this.platform = CollectionPlatformFamily.macos,
    this.androidSharedStorageEnabled = false,
  });

  /// Directory used as the default Collection root.
  final Directory root;

  /// Platform family used to decide available location surfaces.
  final CollectionPlatformFamily platform;

  /// Whether Android shared-storage document-tree roots are enabled.
  final bool androidSharedStorageEnabled;

  @override
  Future<CollectionLocationRef> defaultLocalCollectionLocation() async {
    await root.create(recursive: true);
    return CollectionLocationRef(
      kind: _defaultKindFor(platform),
      value: root.absolute.path,
    );
  }

  @override
  Future<CollectionLocationRef> createCollectionAtDirectory(
    Directory root,
  ) async {
    _ensureDesktopFolderSelection();
    await root.create(recursive: true);
    return CollectionLocationRef(
      kind: CollectionLocationKind.localFileSystem,
      value: root.absolute.path,
    );
  }

  @override
  Future<CollectionLocationRef> openCollectionAtDirectory(
    Directory root,
  ) async {
    _ensureDesktopFolderSelection();
    if (!await root.exists()) {
      throw const CollectionLocationException(
        code: 'collection-root-missing',
        message: 'The selected Collection folder does not exist.',
      );
    }
    return CollectionLocationRef(
      kind: CollectionLocationKind.localFileSystem,
      value: root.absolute.path,
    );
  }

  @override
  Future<CollectionLocationRef> openAndroidDocumentTree({
    required String persistedTreeUri,
  }) async {
    if (platform != CollectionPlatformFamily.android) {
      throw const CollectionLocationException(
        code: 'unsupported-location-kind',
        message: 'Document-tree Collections are only available on Android.',
      );
    }
    if (!androidSharedStorageEnabled) {
      throw const CollectionLocationException(
        code: 'shared-storage-feature-gated',
        message:
            'Android shared-storage Collections require device verification.',
      );
    }
    if (persistedTreeUri.trim().isEmpty) {
      throw const CollectionLocationException(
        code: 'missing-document-tree-grant',
        message: 'A persisted Android document-tree grant is required.',
      );
    }
    return CollectionLocationRef(
      kind: CollectionLocationKind.documentTree,
      value: persistedTreeUri,
    );
  }

  @override
  CollectionLocationDecision locationDecision() {
    return CollectionLocationDecision(
      platform: platform,
      defaultKind: _defaultKindFor(platform),
      supportsDesktopFolderSelection: _isDesktop(platform),
      supportsAndroidSharedStorage:
          platform == CollectionPlatformFamily.android,
      requiresGrantPersistenceVerification:
          platform == CollectionPlatformFamily.android,
      sharedStorageFeatureReady:
          platform == CollectionPlatformFamily.android &&
          androidSharedStorageEnabled,
    );
  }

  void _ensureDesktopFolderSelection() {
    if (!_isDesktop(platform)) {
      throw const CollectionLocationException(
        code: 'desktop-folder-selection-unavailable',
        message:
            'User-selected Collection folders are available on desktop only.',
      );
    }
  }
}

CollectionLocationKind _defaultKindFor(CollectionPlatformFamily platform) {
  switch (platform) {
    case CollectionPlatformFamily.macos:
    case CollectionPlatformFamily.windows:
    case CollectionPlatformFamily.linux:
      return CollectionLocationKind.localFileSystem;
    case CollectionPlatformFamily.android:
    case CollectionPlatformFamily.ios:
      return CollectionLocationKind.appManaged;
    case CollectionPlatformFamily.web:
      return CollectionLocationKind.appManaged;
  }
}

bool _isDesktop(CollectionPlatformFamily platform) {
  return platform == CollectionPlatformFamily.macos ||
      platform == CollectionPlatformFamily.windows ||
      platform == CollectionPlatformFamily.linux;
}
