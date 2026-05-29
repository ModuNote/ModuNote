import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_discovery_result.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/host/extension_package_source_kind.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:path_provider/path_provider.dart';

export 'package:modu_note/extensions/host/extension_discovery_result.dart';
export 'package:modu_note/extensions/host/extension_package_source_kind.dart';

/// Build mode used to resolve duplicate extension package ids.
enum ExtensionHostBuildMode {
  /// Debug build behavior.
  debug,

  /// Profile build behavior.
  profile,

  /// Release build behavior.
  release,
}

/// Discovers extension manifests for one platform-aware source.
abstract interface class ExtensionPackageSource {
  /// Stable source kind used for precedence and diagnostics.
  ExtensionPackageSourceKind get kind;

  /// Whether this source is supported on the current platform.
  bool get isSupported;

  /// Discovers extension packages and returns redacted diagnostics.
  Future<ExtensionDiscoveryResult> discover();
}

/// Coordinates extension discovery across active package sources.
class ExtensionDiscoveryService {
  /// Creates a platform-aware discovery service.
  const ExtensionDiscoveryService({
    required List<ExtensionPackageSource> sources,
    required ExtensionHostBuildMode buildMode,
  }) : _sources = sources,
       _buildMode = buildMode;

  /// Creates the default extension discovery service for the running app.
  factory ExtensionDiscoveryService.defaults({
    String? projectRootPath,
    InstalledExtensionStore? installedExtensionStore,
  }) {
    return ExtensionDiscoveryService(
      sources: <ExtensionPackageSource>[
        const BundledExtensionPackageSource(),
        InstalledExtensionPackageSource(
          store: installedExtensionStore,
          reservedIdentityResolver: const BundledExtensionIdentityResolver(),
        ),
      ],
      buildMode: currentExtensionHostBuildMode(),
    );
  }

  /// Creates a discovery service with only the project-local source enabled.
  factory ExtensionDiscoveryService.projectLocalOnly({
    required String projectRootPath,
  }) {
    return ExtensionDiscoveryService(
      sources: <ExtensionPackageSource>[
        ProjectLocalExtensionPackageSource(projectRootPath: projectRootPath),
      ],
      buildMode: currentExtensionHostBuildMode(),
    );
  }

  final List<ExtensionPackageSource> _sources;
  final ExtensionHostBuildMode _buildMode;

  /// Discovers, validates, and de-duplicates extension packages.
  Future<ExtensionDiscoveryResult> discover() async {
    final List<_SourceDiscoveryResult> sourceResults =
        <_SourceDiscoveryResult>[];
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    for (final ExtensionPackageSource source in _sources) {
      if (!source.isSupported) {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.info,
            reason: 'extension-source-unsupported',
            message:
                'Extension source ${source.kind.name} is unsupported on this platform.',
          ),
        );
        continue;
      }
      try {
        final ExtensionDiscoveryResult result = await source.discover();
        sourceResults.add(
          _SourceDiscoveryResult(source: source, result: result),
        );
        diagnostics.addAll(result.diagnostics);
      } on Object {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'extension-source-discovery-failed',
            message:
                'Extension source ${source.kind.name} failed during discovery.',
          ),
        );
      }
    }
    return _resolveSourcePrecedence(sourceResults, diagnostics);
  }

  ExtensionDiscoveryResult _resolveSourcePrecedence(
    List<_SourceDiscoveryResult> sourceResults,
    List<ExtensionDiagnostic> diagnostics,
  ) {
    final Map<String, _DiscoveredPackage> selectedById =
        <String, _DiscoveredPackage>{};
    for (final _SourceDiscoveryResult sourceResult in sourceResults) {
      for (final ExtensionPackageManifest package
          in sourceResult.result.extensions) {
        final String extensionId = package.moduNote.id;
        final _DiscoveredPackage candidate = _DiscoveredPackage(
          package: package,
          sourceKind: sourceResult.source.kind,
        );
        final _DiscoveredPackage? selected = selectedById[extensionId];
        if (selected == null) {
          selectedById[extensionId] = candidate;
          continue;
        }
        final _DiscoveredPackage winner = _preferredPackage(
          selected,
          candidate,
        );
        final _DiscoveredPackage shadowed = identical(winner, selected)
            ? candidate
            : selected;
        selectedById[extensionId] = winner;
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: extensionId,
            level: ExtensionDiagnosticLevel.warning,
            reason: 'duplicate-extension-shadowed',
            message:
                'Duplicate extension id shadowed; selected source ${winner.sourceKind.name}, shadowed source ${shadowed.sourceKind.name}.',
          ),
        );
      }
    }
    return ExtensionDiscoveryResult(
      extensions: List<ExtensionPackageManifest>.unmodifiable(
        selectedById.values.map(
          (_DiscoveredPackage discovered) => discovered.package,
        ),
      ),
      diagnostics: List<ExtensionDiagnostic>.unmodifiable(diagnostics),
    );
  }

  _DiscoveredPackage _preferredPackage(
    _DiscoveredPackage current,
    _DiscoveredPackage candidate,
  ) {
    final int currentRank = _sourceRank(current.sourceKind);
    final int candidateRank = _sourceRank(candidate.sourceKind);
    return candidateRank > currentRank ? candidate : current;
  }

  int _sourceRank(ExtensionPackageSourceKind kind) {
    switch (_buildMode) {
      case ExtensionHostBuildMode.debug:
        switch (kind) {
          case ExtensionPackageSourceKind.projectLocal:
            return 3;
          case ExtensionPackageSourceKind.installed:
            return 2;
          case ExtensionPackageSourceKind.bundled:
            return 1;
          case ExtensionPackageSourceKind.unknown:
            return 0;
        }
      case ExtensionHostBuildMode.profile:
      case ExtensionHostBuildMode.release:
        switch (kind) {
          case ExtensionPackageSourceKind.bundled:
            return 3;
          case ExtensionPackageSourceKind.installed:
            return 2;
          case ExtensionPackageSourceKind.projectLocal:
            return 1;
          case ExtensionPackageSourceKind.unknown:
            return 0;
        }
    }
  }
}

/// Discovers prebuilt project-local extension packages.
class ProjectLocalExtensionPackageSource implements ExtensionPackageSource {
  /// Creates a project-local discovery source.
  const ProjectLocalExtensionPackageSource({required this.projectRootPath});

  /// Active ModuNote project root.
  final String projectRootPath;

  @override
  ExtensionPackageSourceKind get kind {
    return ExtensionPackageSourceKind.projectLocal;
  }

  @override
  bool get isSupported {
    return Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  }

  /// Project-local extensions directory.
  String get extensionsRootPath {
    return '$projectRootPath${Platform.pathSeparator}extensions';
  }

  @override
  Future<ExtensionDiscoveryResult> discover() async {
    return discoverSync();
  }

  /// Discovers valid extension packages below the project-local root.
  ExtensionDiscoveryResult discoverSync() {
    final Directory extensionsRoot = Directory(extensionsRootPath);
    try {
      if (!extensionsRoot.existsSync()) {
        return const ExtensionDiscoveryResult(
          extensions: <ExtensionPackageManifest>[],
          diagnostics: <ExtensionDiagnostic>[],
        );
      }
    } on FileSystemException {
      return ExtensionDiscoveryResult(
        extensions: const <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[
          _inaccessibleExtensionsRootDiagnostic(),
        ],
      );
    }
    final List<FileSystemEntity> packageDirectories;
    try {
      packageDirectories = extensionsRoot.listSync();
    } on FileSystemException {
      return const ExtensionDiscoveryResult(
        extensions: <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'inaccessible-extensions-root',
            message: 'Extension root could not be read by this app.',
          ),
        ],
      );
    }
    final List<ExtensionPackageManifest> extensions =
        <ExtensionPackageManifest>[];
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    for (final FileSystemEntity entity in packageDirectories) {
      if (entity is! Directory) {
        continue;
      }
      final File packageJson = File(
        '${entity.path}${Platform.pathSeparator}package.json',
      );
      try {
        if (!packageJson.existsSync()) {
          diagnostics.add(
            ExtensionDiagnostic(
              extensionId: 'unknown',
              packageName: _packageDirectoryName(entity),
              level: ExtensionDiagnosticLevel.error,
              reason: 'missing-package-json',
              message: 'Extension package is missing package.json.',
            ),
          );
          continue;
        }
        extensions.add(
          ExtensionPackageManifest.fromJsonString(
            packageJson.readAsStringSync(),
            packageRootPath: entity.absolute.path,
            sourceKind: ExtensionPackageSourceKind.projectLocal,
          ),
        );
      } on FileSystemException {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: 'unknown',
            packageName: _packageDirectoryName(entity),
            level: ExtensionDiagnosticLevel.error,
            reason: 'inaccessible-package-json',
            message: 'Extension package metadata could not be read.',
          ),
        );
      } on ExtensionManifestException catch (error) {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: error.reason,
            message: _redactedManifestMessage(error),
          ),
        );
      } on FormatException {
        diagnostics.add(
          const ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'invalid-package-json',
            message: 'Extension package.json is not valid JSON.',
          ),
        );
      }
    }
    return ExtensionDiscoveryResult(
      extensions: List<ExtensionPackageManifest>.unmodifiable(extensions),
      diagnostics: List<ExtensionDiagnostic>.unmodifiable(diagnostics),
    );
  }

  ExtensionDiagnostic _inaccessibleExtensionsRootDiagnostic() {
    return const ExtensionDiagnostic(
      extensionId: 'unknown',
      level: ExtensionDiagnosticLevel.error,
      reason: 'inaccessible-extensions-root',
      message: 'Extension root could not be read by this app.',
    );
  }

  String _packageDirectoryName(Directory directory) {
    return directory.uri.pathSegments.isEmpty
        ? directory.path
        : directory.uri.pathSegments.last;
  }

  String _redactedManifestMessage(ExtensionManifestException error) {
    return 'Invalid extension manifest field ${error.field}: ${error.reason}.';
  }
}

/// Discovers first-party extension packages from bundled Flutter assets.
class BundledExtensionPackageSource implements ExtensionPackageSource {
  /// Creates a bundled extension package source.
  const BundledExtensionPackageSource({
    AssetBundle? assetBundle,
    this.indexAssetPath = 'assets/extensions/extensions.json',
  }) : _assetBundle = assetBundle;

  final AssetBundle? _assetBundle;

  /// Flutter asset key for the generated bundled extension index.
  final String indexAssetPath;

  @override
  ExtensionPackageSourceKind get kind {
    return ExtensionPackageSourceKind.bundled;
  }

  @override
  bool get isSupported {
    return true;
  }

  @override
  Future<ExtensionDiscoveryResult> discover() async {
    final AssetBundle bundle = _assetBundle ?? rootBundle;
    final String indexContents;
    try {
      indexContents = await bundle.loadString(indexAssetPath);
    } on FlutterError {
      return const ExtensionDiscoveryResult(
        extensions: <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.info,
            reason: 'no-bundled-extensions',
            message: 'No bundled extension index is available.',
          ),
        ],
      );
    }
    final Object? decoded = jsonDecode(indexContents);
    if (decoded is! Map) {
      return const ExtensionDiscoveryResult(
        extensions: <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'invalid-bundled-extension-index',
            message: 'Bundled extension index is not a JSON object.',
          ),
        ],
      );
    }
    return _discoverIndexedPackages(bundle, _objectMap(decoded));
  }

  Future<ExtensionDiscoveryResult> _discoverIndexedPackages(
    AssetBundle bundle,
    Map<String, Object?> index,
  ) async {
    final Object? rawExtensions = index['extensions'];
    if (rawExtensions is! List) {
      return const ExtensionDiscoveryResult(
        extensions: <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[
          ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'invalid-bundled-extension-index',
            message: 'Bundled extension index is missing extensions.',
          ),
        ],
      );
    }
    final List<ExtensionPackageManifest> extensions =
        <ExtensionPackageManifest>[];
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    for (final Object? item in rawExtensions) {
      if (item is! Map) {
        diagnostics.add(_invalidBundledPackageDiagnostic());
        continue;
      }
      final Map<String, Object?> entry = _objectMap(item);
      final String? packageAssetPath = _stringValue(entry['packageAssetPath']);
      final String? assetRootPath = _stringValue(entry['assetRootPath']);
      final List<String>? widgetAssetPaths = _stringList(
        entry['widgetAssetPaths'],
      );
      if (packageAssetPath == null ||
          assetRootPath == null ||
          widgetAssetPaths == null) {
        diagnostics.add(_invalidBundledPackageDiagnostic());
        continue;
      }
      try {
        final String packageContents = await bundle.loadString(
          packageAssetPath,
        );
        final ExtensionWidgetAssetLocator assetLocator =
            ExtensionWidgetAssetLocator.bundled(
              assetRootPath: assetRootPath,
              assetPaths: widgetAssetPaths,
            );
        final ExtensionPackageManifest package =
            ExtensionPackageManifest.fromJsonString(
              packageContents,
              assetLocator: assetLocator,
              sourceKind: ExtensionPackageSourceKind.bundled,
            );
        final ExtensionDiagnostic? packageDiagnostic = _validateBundledPackage(
          entry,
          package,
        );
        if (packageDiagnostic != null) {
          diagnostics.add(packageDiagnostic);
          continue;
        }
        extensions.add(package);
      } on Object {
        diagnostics.add(
          const ExtensionDiagnostic(
            extensionId: 'unknown',
            level: ExtensionDiagnosticLevel.error,
            reason: 'invalid-bundled-extension-package',
            message: 'Bundled extension package metadata is invalid.',
          ),
        );
      }
    }
    return ExtensionDiscoveryResult(
      extensions: List<ExtensionPackageManifest>.unmodifiable(extensions),
      diagnostics: List<ExtensionDiagnostic>.unmodifiable(diagnostics),
    );
  }

  ExtensionDiagnostic? _validateBundledPackage(
    Map<String, Object?> entry,
    ExtensionPackageManifest package,
  ) {
    final String? expectedId = _stringValue(entry['id']);
    final String? expectedPackageName = _stringValue(entry['packageName']);
    final String? expectedPackageVersion = _stringValue(
      entry['packageVersion'],
    );
    if (expectedId != null && expectedId != package.moduNote.id) {
      return ExtensionDiagnostic(
        extensionId: package.moduNote.id,
        level: ExtensionDiagnosticLevel.error,
        reason: 'bundled-extension-id-mismatch',
        message: 'Bundled extension id does not match the bundle index.',
      );
    }
    if (expectedPackageName != null &&
        expectedPackageName != package.packageName) {
      return ExtensionDiagnostic(
        extensionId: package.moduNote.id,
        level: ExtensionDiagnosticLevel.error,
        reason: 'bundled-extension-package-mismatch',
        message:
            'Bundled extension package name does not match the bundle index.',
      );
    }
    if (expectedPackageVersion != null &&
        expectedPackageVersion != package.packageVersion) {
      return ExtensionDiagnostic(
        extensionId: package.moduNote.id,
        level: ExtensionDiagnosticLevel.error,
        reason: 'bundled-extension-version-mismatch',
        message:
            'Bundled extension package version does not match the bundle index.',
      );
    }
    for (final ExtensionPanelContribution panel
        in package.moduNote.contributes.panels) {
      if (package.assetLocator?.containsPackageAsset(panel.html) != true) {
        return ExtensionDiagnostic(
          extensionId: package.moduNote.id,
          level: ExtensionDiagnosticLevel.error,
          reason: 'missing-bundled-widget-asset',
          message: 'Bundled extension panel references a missing widget asset.',
        );
      }
    }
    return null;
  }

  ExtensionDiagnostic _invalidBundledPackageDiagnostic() {
    return const ExtensionDiagnostic(
      extensionId: 'unknown',
      level: ExtensionDiagnosticLevel.error,
      reason: 'invalid-bundled-extension-entry',
      message: 'Bundled extension index contains an invalid entry.',
    );
  }
}

/// Resolves extension identities reserved by bundled first-party packages.
abstract interface class ReservedExtensionIdentityResolver {
  /// Returns reserved extension ids.
  Future<Set<String>> reservedExtensionIds();
}

/// Reads reserved extension ids from bundled extension resources.
class BundledExtensionIdentityResolver
    implements ReservedExtensionIdentityResolver {
  /// Creates a bundled identity resolver.
  const BundledExtensionIdentityResolver({
    AssetBundle? assetBundle,
    this.indexAssetPath = 'assets/extensions/extensions.json',
  }) : _assetBundle = assetBundle;

  final AssetBundle? _assetBundle;

  /// Flutter asset key for the generated bundled extension index.
  final String indexAssetPath;

  @override
  Future<Set<String>> reservedExtensionIds() async {
    final AssetBundle bundle = _assetBundle ?? rootBundle;
    try {
      final String indexContents = await bundle.loadString(indexAssetPath);
      final Object? decoded = jsonDecode(indexContents);
      if (decoded is! Map) {
        return const <String>{};
      }
      final Object? rawExtensions = _objectMap(decoded)['extensions'];
      if (rawExtensions is! List) {
        return const <String>{};
      }
      final Set<String> ids = <String>{};
      for (final Object? item in rawExtensions) {
        if (item is! Map) {
          continue;
        }
        final Map<String, Object?> entry = _objectMap(item);
        final String? id = _stringValue(entry['id']);
        if (id != null) {
          ids.add(id);
          continue;
        }
        final String? packageAssetPath = _stringValue(
          entry['packageAssetPath'],
        );
        if (packageAssetPath == null) {
          continue;
        }
        try {
          final String packageContents = await bundle.loadString(
            packageAssetPath,
          );
          ids.add(
            ExtensionPackageManifest.fromJsonString(
              packageContents,
            ).moduNote.id,
          );
        } on Object {
          continue;
        }
      }
      return Set<String>.unmodifiable(ids);
    } on Object {
      return const <String>{};
    }
  }
}

/// Discovers user-installed extension packages from app-owned storage.
class InstalledExtensionPackageSource implements ExtensionPackageSource {
  /// Creates an installed extension package source.
  const InstalledExtensionPackageSource({
    InstalledExtensionStore? store,
    ReservedExtensionIdentityResolver? reservedIdentityResolver,
  }) : _store = store,
       _reservedIdentityResolver = reservedIdentityResolver;

  final InstalledExtensionStore? _store;
  final ReservedExtensionIdentityResolver? _reservedIdentityResolver;

  @override
  ExtensionPackageSourceKind get kind {
    return ExtensionPackageSourceKind.installed;
  }

  @override
  bool get isSupported {
    return !kIsWeb;
  }

  @override
  Future<ExtensionDiscoveryResult> discover() async {
    final InstalledExtensionStore store =
        _store ??
        InstalledExtensionStore(
          rootDirectory: await _defaultInstalledExtensionRoot(),
        );
    final Set<String> reservedIds = await _reservedExtensionIds();
    return store.discoverInstalledPackages(reservedExtensionIds: reservedIds);
  }

  Future<Set<String>> _reservedExtensionIds() async {
    return (_reservedIdentityResolver ??
            const BundledExtensionIdentityResolver())
        .reservedExtensionIds();
  }
}

/// Resolves the default app-owned root for installed extension packages.
Future<Directory> defaultInstalledExtensionRoot() {
  return _defaultInstalledExtensionRoot();
}

Future<Directory> _defaultInstalledExtensionRoot() async {
  final Directory supportDirectory = await getApplicationSupportDirectory();
  return Directory(
    '${supportDirectory.path}${Platform.pathSeparator}extensions'
    '${Platform.pathSeparator}installed',
  );
}

/// Compatibility wrapper for project-local discovery tests and callers.
class ProjectExtensionDiscoveryService {
  /// Creates a project-local discovery service.
  const ProjectExtensionDiscoveryService({required this.projectRootPath});

  /// Active ModuNote project root.
  final String projectRootPath;

  /// Project-local extensions directory.
  String get extensionsRootPath {
    return ProjectLocalExtensionPackageSource(
      projectRootPath: projectRootPath,
    ).extensionsRootPath;
  }

  /// Discovers valid extension packages below the project-local root.
  ExtensionDiscoveryResult discover() {
    return ProjectLocalExtensionPackageSource(
      projectRootPath: projectRootPath,
    ).discoverSync();
  }
}

class _SourceDiscoveryResult {
  const _SourceDiscoveryResult({required this.source, required this.result});

  final ExtensionPackageSource source;
  final ExtensionDiscoveryResult result;
}

class _DiscoveredPackage {
  const _DiscoveredPackage({required this.package, required this.sourceKind});

  final ExtensionPackageManifest package;
  final ExtensionPackageSourceKind sourceKind;
}

/// Resolves the current Flutter build mode.
ExtensionHostBuildMode currentExtensionHostBuildMode() {
  if (kReleaseMode) {
    return ExtensionHostBuildMode.release;
  }
  if (kProfileMode) {
    return ExtensionHostBuildMode.profile;
  }
  return ExtensionHostBuildMode.debug;
}

/// Resolves the default project root used for project-local extensions.
String resolveDefaultExtensionProjectRootPath({
  String? currentDirectoryPath,
  String? resolvedExecutablePath,
}) {
  final List<String> candidates = <String>[
    currentDirectoryPath ?? Directory.current.path,
    if (resolvedExecutablePath != null)
      File(resolvedExecutablePath).parent.path
    else
      File(Platform.resolvedExecutable).parent.path,
  ];
  for (final String candidate in candidates) {
    final String? projectRootPath = _findProjectRootFrom(candidate);
    if (projectRootPath != null) {
      return projectRootPath;
    }
  }
  return candidates.first;
}

String? _findProjectRootFrom(String startPath) {
  Directory directory = Directory(startPath).absolute;
  while (true) {
    final bool hasPubspec = File(
      '${directory.path}${Platform.pathSeparator}pubspec.yaml',
    ).existsSync();
    final bool hasLibDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}lib',
    ).existsSync();
    if (hasPubspec && hasLibDirectory) {
      return directory.path;
    }
    final Directory parent = directory.parent;
    if (parent.path == directory.path) {
      return null;
    }
    directory = parent;
  }
}

Map<String, Object?> _objectMap(Object? value) {
  if (value is! Map) {
    return const <String, Object?>{};
  }
  return <String, Object?>{
    for (final MapEntry<dynamic, dynamic> entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}

String? _stringValue(Object? value) {
  return value is String && value.isNotEmpty ? value : null;
}

List<String>? _stringList(Object? value) {
  if (value is! List) {
    return null;
  }
  final List<String> result = <String>[];
  for (final Object? item in value) {
    if (item is! String || item.isEmpty) {
      return null;
    }
    result.add(item);
  }
  return result;
}
