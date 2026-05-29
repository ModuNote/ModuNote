import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_discovery.dart';
import 'package:modu_note/extensions/host/extension_enablement_store.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';

/// Discovery lifecycle state exposed by the extension host.
enum ExtensionDiscoveryLifecycleStatus {
  /// Discovery has not started yet.
  idle,

  /// A discovery refresh is in progress.
  loading,

  /// The latest discovery refresh completed successfully.
  ready,

  /// The latest discovery refresh failed before producing a usable result.
  failed,
}

/// Immutable host-owned state for discovered extensions and widget sessions.
class ExtensionHostState {
  /// Creates extension host state.
  ExtensionHostState({
    required this.discoveryResult,
    required Set<String> disabledExtensionIds,
    required List<ExtensionWidgetSessionSummary> sessionSummaries,
    this.discoveryStatus = ExtensionDiscoveryLifecycleStatus.idle,
    Set<String> pendingEnablementExtensionIds = const <String>{},
  }) : disabledExtensionIds = Set<String>.unmodifiable(disabledExtensionIds),
       pendingEnablementExtensionIds = Set<String>.unmodifiable(
         pendingEnablementExtensionIds,
       ),
       sessionSummaries = List<ExtensionWidgetSessionSummary>.unmodifiable(
         sessionSummaries,
       );

  /// Current discovery result produced by the host.
  final ExtensionDiscoveryResult discoveryResult;

  /// Current discovery lifecycle status.
  final ExtensionDiscoveryLifecycleStatus discoveryStatus;

  /// Extension ids explicitly disabled by the user.
  final Set<String> disabledExtensionIds;

  /// Extension ids with an enablement update currently being persisted.
  final Set<String> pendingEnablementExtensionIds;

  /// Active widget sessions owned by the extension host.
  final List<ExtensionWidgetSessionSummary> sessionSummaries;

  /// Empty host state used before discovery has run.
  static final ExtensionHostState empty = ExtensionHostState(
    discoveryResult: const ExtensionDiscoveryResult(
      extensions: <ExtensionPackageManifest>[],
      diagnostics: <ExtensionDiagnostic>[],
    ),
    disabledExtensionIds: <String>{},
    sessionSummaries: <ExtensionWidgetSessionSummary>[],
  );

  /// Discovered extension packages.
  List<ExtensionPackageManifest> get extensions {
    return discoveryResult.extensions;
  }

  /// Enabled extension packages.
  List<ExtensionPackageManifest> get enabledExtensions {
    return <ExtensionPackageManifest>[
      for (final ExtensionPackageManifest extension in extensions)
        if (isEnabled(extension.moduNote.id)) extension,
    ];
  }

  /// Whether an extension id is currently enabled.
  bool isEnabled(String extensionId) {
    return isDiscovered(extensionId) &&
        !disabledExtensionIds.contains(extensionId);
  }

  /// Whether an enablement update is currently pending for an extension id.
  bool isEnablementPending(String extensionId) {
    return pendingEnablementExtensionIds.contains(extensionId);
  }

  /// Whether an extension id is currently discovered.
  bool isDiscovered(String extensionId) {
    return extensions.any((ExtensionPackageManifest extension) {
      return extension.moduNote.id == extensionId;
    });
  }
}

/// Host controller for discovery, enablement, and active extension sessions.
class ExtensionHostController extends ChangeNotifier {
  /// Creates an extension host controller.
  ExtensionHostController({
    required ExtensionDiscoveryService discoveryService,
    required ExtensionEnablementStore enablementStore,
    InstalledExtensionStore? installedExtensionStore,
    ReservedExtensionIdentityResolver? reservedIdentityResolver,
    ExtensionWidgetSessionRegistry? sessionRegistry,
  }) : _discoveryService = discoveryService,
       _enablementStore = enablementStore,
       _installedExtensionStore = installedExtensionStore,
       _reservedIdentityResolver = reservedIdentityResolver,
       sessionRegistry = sessionRegistry ?? ExtensionWidgetSessionRegistry();

  /// Creates a controller for bundled, installed, and explicit local packages.
  factory ExtensionHostController.projectLocal({
    String? projectRootPath,
    ExtensionEnablementStore? enablementStore,
    ExtensionDiscoveryService? discoveryService,
    InstalledExtensionStore? installedExtensionStore,
    ReservedExtensionIdentityResolver? reservedIdentityResolver,
    ExtensionWidgetSessionRegistry? sessionRegistry,
  }) {
    final bool hasExplicitProjectRootPath = projectRootPath != null;
    final String rootPath =
        projectRootPath ?? resolveDefaultExtensionProjectRootPath();
    final InstalledExtensionStore effectiveInstalledExtensionStore =
        installedExtensionStore ??
        InstalledExtensionStore(
          rootDirectory: Directory(
            '$rootPath${Platform.pathSeparator}.modu_note'
            '${Platform.pathSeparator}installed_extensions',
          ),
        );
    return ExtensionHostController(
      discoveryService:
          discoveryService ??
          (hasExplicitProjectRootPath
              ? ExtensionDiscoveryService.projectLocalOnly(
                  projectRootPath: rootPath,
                )
              : ExtensionDiscoveryService.defaults(
                  projectRootPath: rootPath,
                  installedExtensionStore: effectiveInstalledExtensionStore,
                )),
      enablementStore:
          enablementStore ??
          FileExtensionEnablementStore(
            filePath:
                '$rootPath${Platform.pathSeparator}.modu_note'
                '${Platform.pathSeparator}extension_enablement.json',
          ),
      installedExtensionStore: effectiveInstalledExtensionStore,
      reservedIdentityResolver: reservedIdentityResolver,
      sessionRegistry: sessionRegistry,
    );
  }

  final ExtensionDiscoveryService _discoveryService;
  final ExtensionEnablementStore _enablementStore;
  final InstalledExtensionStore? _installedExtensionStore;
  final ReservedExtensionIdentityResolver? _reservedIdentityResolver;
  final List<ExtensionDiagnostic> _runtimeDiagnostics = <ExtensionDiagnostic>[];
  final Set<String> _pendingEnablementExtensionIds = <String>{};
  bool _isDisposed = false;
  int _refreshGeneration = 0;

  /// Registry for active extension widget sessions.
  final ExtensionWidgetSessionRegistry sessionRegistry;

  ExtensionHostState _state = ExtensionHostState.empty;

  /// Latest host-owned extension state.
  ExtensionHostState get state {
    return _state;
  }

  /// Whether installed extension management is available on this controller.
  bool get canManageInstalledExtensions {
    return _installedExtensionStore != null;
  }

  /// Previews an imported extension archive before user confirmation.
  Future<InstalledExtensionInstallPlan> prepareInstalledExtensionArchive(
    File archiveFile,
  ) async {
    final InstalledExtensionStore store = _requireInstalledExtensionStore();
    return store.prepareInstallArchive(
      archiveFile: archiveFile,
      reservedExtensionIds: await _reservedExtensionIds(),
    );
  }

  /// Commits an imported extension archive after user confirmation.
  Future<void> commitInstalledExtensionPlan(
    InstalledExtensionInstallPlan plan, {
    required bool allowReplacement,
  }) async {
    final InstalledExtensionStore store = _requireInstalledExtensionStore();
    try {
      await store.commitInstallPlan(plan, allowReplacement: allowReplacement);
      await refresh();
    } on InstalledExtensionStoreException catch (error) {
      recordDiagnostic(
        ExtensionDiagnostic(
          extensionId: error.extensionId,
          level: ExtensionDiagnosticLevel.error,
          reason: error.reason,
          message: error.message,
        ),
      );
      rethrow;
    }
  }

  /// Uninstalls a user-installed extension and disposes active sessions.
  Future<void> uninstallInstalledExtension(String extensionId) async {
    final InstalledExtensionStore store = _requireInstalledExtensionStore();
    await sessionRegistry.disposeSessionForExtension(extensionId);
    await store.uninstallExtension(extensionId);
    await refresh();
  }

  /// Refreshes discovery and persisted enablement state from the host.
  Future<void> refresh() async {
    if (_isDisposed) {
      return;
    }
    final int generation = _refreshGeneration + 1;
    _refreshGeneration = generation;
    _state = ExtensionHostState(
      discoveryResult: _withRuntimeDiagnostics(_state.discoveryResult),
      disabledExtensionIds: _state.disabledExtensionIds,
      sessionSummaries: sessionRegistry.sessionSummaries,
      discoveryStatus: ExtensionDiscoveryLifecycleStatus.loading,
      pendingEnablementExtensionIds: _pendingEnablementExtensionIds,
    );
    notifyListeners();
    final ExtensionEnablementSnapshot snapshot = _enablementStore.load();
    final ExtensionDiscoveryResult discoveryResult;
    try {
      discoveryResult = await _discoveryService.discover();
    } on Object {
      if (_isDisposed || generation != _refreshGeneration) {
        return;
      }
      _state = ExtensionHostState(
        discoveryResult: _withRuntimeDiagnostics(
          const ExtensionDiscoveryResult(
            extensions: <ExtensionPackageManifest>[],
            diagnostics: <ExtensionDiagnostic>[
              ExtensionDiagnostic(
                extensionId: 'unknown',
                level: ExtensionDiagnosticLevel.error,
                reason: 'extension-discovery-failed',
                message: 'Extension discovery failed.',
              ),
            ],
          ),
        ),
        disabledExtensionIds: _state.disabledExtensionIds,
        sessionSummaries: sessionRegistry.sessionSummaries,
        discoveryStatus: ExtensionDiscoveryLifecycleStatus.failed,
        pendingEnablementExtensionIds: _pendingEnablementExtensionIds,
      );
      notifyListeners();
      return;
    }
    if (_isDisposed || generation != _refreshGeneration) {
      return;
    }
    final ExtensionDiscoveryResult effectiveDiscoveryResult =
        _withContributionDiagnostics(discoveryResult);
    final Set<String> discoveredIds = <String>{
      for (final ExtensionPackageManifest extension
          in discoveryResult.extensions)
        extension.moduNote.id,
    };
    final Set<String> disabledExtensionIds = <String>{
      for (final String extensionId in snapshot.disabledExtensionIds)
        if (discoveredIds.contains(extensionId)) extensionId,
    };
    final Set<String> activeExtensionIds = <String>{
      for (final String extensionId in discoveredIds)
        if (!disabledExtensionIds.contains(extensionId)) extensionId,
    };
    for (final ExtensionWidgetSessionSummary summary
        in sessionRegistry.sessionSummaries) {
      if (!activeExtensionIds.contains(summary.extensionId)) {
        unawaited(
          sessionRegistry.disposeSessionForExtension(summary.extensionId),
        );
      }
    }
    _state = ExtensionHostState(
      discoveryResult: _withRuntimeDiagnostics(effectiveDiscoveryResult),
      disabledExtensionIds: disabledExtensionIds,
      sessionSummaries: sessionRegistry.sessionSummaries,
      discoveryStatus: ExtensionDiscoveryLifecycleStatus.ready,
      pendingEnablementExtensionIds: _pendingEnablementExtensionIds,
    );
    notifyListeners();
  }

  /// Records a runtime extension diagnostic through host-owned state.
  void recordDiagnostic(ExtensionDiagnostic diagnostic) {
    if (_isDisposed) {
      return;
    }
    _runtimeDiagnostics.add(diagnostic);
    publishWidgetSessionState();
  }

  /// Publishes the current widget session registry summaries into host state.
  void publishWidgetSessionState() {
    if (_isDisposed) {
      return;
    }
    _state = ExtensionHostState(
      discoveryResult: _withRuntimeDiagnostics(_state.discoveryResult),
      disabledExtensionIds: _state.disabledExtensionIds,
      sessionSummaries: sessionRegistry.sessionSummaries,
      discoveryStatus: _state.discoveryStatus,
      pendingEnablementExtensionIds: _pendingEnablementExtensionIds,
    );
    notifyListeners();
  }

  /// Returns whether an extension is enabled.
  bool isExtensionEnabled(String extensionId) {
    return _state.isEnabled(extensionId);
  }

  /// Enables or disables a discovered extension.
  Future<void> setExtensionEnabled(
    String extensionId, {
    required bool isEnabled,
  }) async {
    if (_isDisposed) {
      return;
    }
    final bool isDiscovered = _state.extensions.any(
      (ExtensionPackageManifest extension) =>
          extension.moduNote.id == extensionId,
    );
    if (!isDiscovered ||
        _state.isEnabled(extensionId) == isEnabled ||
        _pendingEnablementExtensionIds.contains(extensionId)) {
      return;
    }
    _setEnablementPending(extensionId: extensionId, isPending: true);
    final ExtensionEnablementSnapshot nextSnapshot =
        ExtensionEnablementSnapshot(
          disabledExtensionIds: _state.disabledExtensionIds,
        ).withExtensionEnabled(extensionId: extensionId, isEnabled: isEnabled);
    try {
      _enablementStore.save(nextSnapshot);
    } on Object {
      _runtimeDiagnostics.add(
        ExtensionDiagnostic(
          extensionId: extensionId,
          level: ExtensionDiagnosticLevel.error,
          reason: 'extension-enablement-save-failed',
          message: 'Could not update extension enablement state.',
        ),
      );
      _setEnablementPending(extensionId: extensionId, isPending: false);
      return;
    }
    if (!isEnabled) {
      await sessionRegistry.disposeSessionForExtension(extensionId);
    }
    _pendingEnablementExtensionIds.remove(extensionId);
    await refresh();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(sessionRegistry.dispose());
    super.dispose();
  }

  ExtensionDiscoveryResult _withRuntimeDiagnostics(
    ExtensionDiscoveryResult discoveryResult,
  ) {
    if (_runtimeDiagnostics.isEmpty) {
      return discoveryResult;
    }
    return ExtensionDiscoveryResult(
      extensions: discoveryResult.extensions,
      diagnostics: <ExtensionDiagnostic>[
        ...discoveryResult.diagnostics,
        ..._runtimeDiagnostics,
      ],
    );
  }

  ExtensionDiscoveryResult _withContributionDiagnostics(
    ExtensionDiscoveryResult discoveryResult,
  ) {
    final List<ExtensionDiagnostic> contributionDiagnostics =
        <ExtensionDiagnostic>[];
    const ExtensionContributionAdapter().contributionsForPackages(
      discoveryResult.extensions,
      diagnosticSink: contributionDiagnostics.add,
    );
    if (contributionDiagnostics.isEmpty) {
      return discoveryResult;
    }
    return ExtensionDiscoveryResult(
      extensions: discoveryResult.extensions,
      diagnostics: <ExtensionDiagnostic>[
        ...discoveryResult.diagnostics,
        ...contributionDiagnostics,
      ],
    );
  }

  void _setEnablementPending({
    required String extensionId,
    required bool isPending,
  }) {
    if (isPending) {
      _pendingEnablementExtensionIds.add(extensionId);
    } else {
      _pendingEnablementExtensionIds.remove(extensionId);
    }
    _state = ExtensionHostState(
      discoveryResult: _withRuntimeDiagnostics(_state.discoveryResult),
      disabledExtensionIds: _state.disabledExtensionIds,
      sessionSummaries: sessionRegistry.sessionSummaries,
      discoveryStatus: _state.discoveryStatus,
      pendingEnablementExtensionIds: _pendingEnablementExtensionIds,
    );
    notifyListeners();
  }

  InstalledExtensionStore _requireInstalledExtensionStore() {
    final InstalledExtensionStore? store = _installedExtensionStore;
    if (store == null) {
      throw StateError('Installed extension management is unavailable.');
    }
    return store;
  }

  Future<Set<String>> _reservedExtensionIds() {
    return (_reservedIdentityResolver ??
            const BundledExtensionIdentityResolver())
        .reservedExtensionIds();
  }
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
