import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_discovery.dart'
    hide resolveDefaultExtensionProjectRootPath;
import 'package:modu_note/extensions/host/extension_enablement_store.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';

/// Verifies host-owned extension discovery, enablement, and session state.
void main() {
  test(
    'persists disabled extensions and disposes their widget sessions',
    () async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-extension-host-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeExtension(projectRoot, extensionId: 'modunote.demo');
      final String storePath =
          '${projectRoot.path}${Platform.pathSeparator}.modu_note'
          '${Platform.pathSeparator}extension_enablement.json';
      final ExtensionWidgetSessionRegistry sessionRegistry =
          ExtensionWidgetSessionRegistry();
      final ExtensionHostController controller =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: FileExtensionEnablementStore(filePath: storePath),
            sessionRegistry: sessionRegistry,
          );
      addTearDown(controller.dispose);
      await controller.refresh();

      final ExtensionWidgetSession session = sessionRegistry.createSession(
        extensionId: 'modunote.demo',
        panelId: 'modunote.demo.panel',
      );
      await controller.setExtensionEnabled('modunote.demo', isEnabled: false);

      expect(controller.state.isEnabled('modunote.demo'), isFalse);
      expect(session.isDisposed, isTrue);
      expect(sessionRegistry.sessionForExtension('modunote.demo'), isNull);

      final ExtensionHostController restoredController =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: FileExtensionEnablementStore(filePath: storePath),
          );
      addTearDown(restoredController.dispose);
      await restoredController.refresh();

      expect(restoredController.state.isEnabled('modunote.demo'), isFalse);
    },
  );

  test(
    'filters disabled extension contributions from workbench registration',
    () async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-extension-host-contributions-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeExtension(projectRoot, extensionId: 'modunote.demo');
      final ExtensionHostController controller =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: MemoryExtensionEnablementStore(),
          );
      addTearDown(controller.dispose);
      await controller.refresh();
      await controller.setExtensionEnabled('modunote.demo', isEnabled: false);

      final List<WorkbenchContribution> contributions =
          const ExtensionContributionAdapter().contributionsForPackages(
            controller.state.extensions,
            isExtensionEnabled: controller.isExtensionEnabled,
          );

      expect(contributions, isEmpty);
    },
  );

  test(
    'publishes pending enablement state and diagnostic on save failure',
    () async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-extension-host-enable-failed-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeExtension(projectRoot, extensionId: 'modunote.demo');
      late ExtensionHostController controller;
      final _FailingEnablementStore store = _FailingEnablementStore(
        initialSnapshot: ExtensionEnablementSnapshot(
          disabledExtensionIds: const <String>['modunote.demo'],
        ),
        onSave: () {
          expect(controller.state.isEnablementPending('modunote.demo'), isTrue);
        },
      );
      controller = ExtensionHostController.projectLocal(
        projectRootPath: projectRoot.path,
        enablementStore: store,
      );
      addTearDown(controller.dispose);
      await controller.refresh();

      expect(controller.state.isEnabled('modunote.demo'), isFalse);

      await controller.setExtensionEnabled('modunote.demo', isEnabled: true);

      expect(controller.state.isEnabled('modunote.demo'), isFalse);
      expect(controller.state.isEnablementPending('modunote.demo'), isFalse);
      expect(
        controller.state.discoveryResult.diagnostics.single.reason,
        'extension-enablement-save-failed',
      );
    },
  );

  test(
    'refresh disposes sessions for extensions that are no longer valid',
    () async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-extension-host-refresh-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      final Directory extensionRoot = _writeExtension(
        projectRoot,
        extensionId: 'modunote.demo',
      );
      final ExtensionWidgetSessionRegistry sessionRegistry =
          ExtensionWidgetSessionRegistry();
      final ExtensionHostController controller =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: MemoryExtensionEnablementStore(),
            sessionRegistry: sessionRegistry,
          );
      addTearDown(controller.dispose);
      await controller.refresh();
      final ExtensionWidgetSession session = sessionRegistry.createSession(
        extensionId: 'modunote.demo',
        panelId: 'modunote.demo.panel',
      );

      extensionRoot.deleteSync(recursive: true);
      await controller.refresh();

      expect(controller.state.isEnabled('modunote.demo'), isFalse);
      expect(controller.state.sessionSummaries, isEmpty);
      expect(session.isDisposed, isTrue);
    },
  );

  test('refresh exposes diagnostics for reserved command handlers', () async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-host-command-diagnostic-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    _writeExtension(
      projectRoot,
      extensionId: 'modunote.demo',
      commandHandler: 'background',
    );

    final ExtensionHostController controller =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
        );
    addTearDown(controller.dispose);
    await controller.refresh();

    expect(
      controller.state.discoveryResult.diagnostics.single.reason,
      'unsupported-command-handler',
    );
  });

  test('exposes immutable state collections', () {
    final ExtensionHostState state = ExtensionHostState(
      discoveryResult: const ExtensionDiscoveryResult(
        extensions: <ExtensionPackageManifest>[],
        diagnostics: <ExtensionDiagnostic>[],
      ),
      disabledExtensionIds: <String>{'modunote.demo'},
      sessionSummaries: const <ExtensionWidgetSessionSummary>[],
    );

    expect(
      () => state.disabledExtensionIds.add('modunote.other'),
      throwsUnsupportedError,
    );
    expect(
      () => state.sessionSummaries.add(
        const ExtensionWidgetSessionSummary(
          sessionId: ExtensionWidgetSessionId('session-1'),
          extensionId: 'modunote.demo',
          panelId: 'modunote.demo.panel',
        ),
      ),
      throwsUnsupportedError,
    );
  });

  test('resolves project root from macOS build output descendants', () {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-host-root-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    File(
      '${projectRoot.path}/pubspec.yaml',
    ).writeAsStringSync('name: modu_note\n');
    Directory('${projectRoot.path}/lib').createSync();
    Directory('${projectRoot.path}/extensions').createSync();
    final Directory executableDirectory = Directory(
      '${projectRoot.path}/build/macos/Build/Products/Debug/'
      'modu_note.app/Contents/MacOS',
    )..createSync(recursive: true);

    final String resolvedPath = resolveDefaultExtensionProjectRootPath(
      currentDirectoryPath: executableDirectory.path,
      resolvedExecutablePath: '${executableDirectory.path}/modu_note',
    );

    expect(resolvedPath, projectRoot.absolute.path);
  });

  test(
    'does not trust extensions-only ancestor directories as project roots',
    () {
      final Directory ancestor = Directory.systemTemp.createTempSync(
        'modunote-extension-host-ancestor-',
      );
      addTearDown(() {
        ancestor.deleteSync(recursive: true);
      });
      Directory('${ancestor.path}/extensions').createSync();
      final Directory child = Directory('${ancestor.path}/nested/build/output')
        ..createSync(recursive: true);

      final String resolvedPath = resolveDefaultExtensionProjectRootPath(
        currentDirectoryPath: child.path,
        resolvedExecutablePath: '${child.path}/modu_note',
      );

      expect(resolvedPath, child.absolute.path);
    },
  );

  test(
    'prefers project-local duplicate extension ids in debug builds',
    () async {
      final ExtensionDiscoveryService discoveryService =
          ExtensionDiscoveryService(
            sources: <ExtensionPackageSource>[
              _StaticPackageSource(
                kind: ExtensionPackageSourceKind.bundled,
                packages: <ExtensionPackageManifest>[
                  _manifest(
                    extensionId: 'modunote.demo',
                    packageName: 'bundled-demo',
                  ),
                ],
              ),
              _StaticPackageSource(
                kind: ExtensionPackageSourceKind.projectLocal,
                packages: <ExtensionPackageManifest>[
                  _manifest(
                    extensionId: 'modunote.demo',
                    packageName: 'local-demo',
                  ),
                ],
              ),
            ],
            buildMode: ExtensionHostBuildMode.debug,
          );

      final ExtensionDiscoveryResult result = await discoveryService.discover();

      expect(result.extensions.single.packageName, 'local-demo');
      expect(result.diagnostics.single.reason, 'duplicate-extension-shadowed');
    },
  );

  test('prefers bundled duplicate extension ids in release builds', () async {
    final ExtensionDiscoveryService discoveryService =
        ExtensionDiscoveryService(
          sources: <ExtensionPackageSource>[
            _StaticPackageSource(
              kind: ExtensionPackageSourceKind.projectLocal,
              packages: <ExtensionPackageManifest>[
                _manifest(
                  extensionId: 'modunote.demo',
                  packageName: 'local-demo',
                ),
              ],
            ),
            _StaticPackageSource(
              kind: ExtensionPackageSourceKind.bundled,
              packages: <ExtensionPackageManifest>[
                _manifest(
                  extensionId: 'modunote.demo',
                  packageName: 'bundled-demo',
                ),
              ],
            ),
          ],
          buildMode: ExtensionHostBuildMode.release,
        );

    final ExtensionDiscoveryResult result = await discoveryService.discover();

    expect(result.extensions.single.packageName, 'bundled-demo');
    expect(result.diagnostics.single.reason, 'duplicate-extension-shadowed');
  });

  test('default discovery does not scan project-local extensions', () async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-host-default-sources-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    _writeExtension(projectRoot, extensionId: 'modunote.local-only');
    final InstalledExtensionStore installedExtensionStore =
        InstalledExtensionStore(
          rootDirectory: Directory(
            '${projectRoot.path}${Platform.pathSeparator}.modu_note'
            '${Platform.pathSeparator}installed_extensions',
          ),
        );
    final ExtensionDiscoveryService discoveryService =
        ExtensionDiscoveryService.defaults(
          projectRootPath: projectRoot.path,
          installedExtensionStore: installedExtensionStore,
        );

    final ExtensionDiscoveryResult result = await discoveryService.discover();

    expect(
      result.extensions.map(
        (ExtensionPackageManifest package) => package.moduNote.id,
      ),
      isNot(contains('modunote.local-only')),
    );
  });

  test('ignores stale async discovery refresh completions', () async {
    final _QueuedPackageSource source = _QueuedPackageSource();
    final ExtensionHostController controller = ExtensionHostController(
      discoveryService: ExtensionDiscoveryService(
        sources: <ExtensionPackageSource>[source],
        buildMode: ExtensionHostBuildMode.debug,
      ),
      enablementStore: MemoryExtensionEnablementStore(),
    );
    addTearDown(controller.dispose);

    final Future<void> firstRefresh = controller.refresh();
    final Future<void> secondRefresh = controller.refresh();
    source.completeLatest(<ExtensionPackageManifest>[
      _manifest(extensionId: 'modunote.second', packageName: 'second-demo'),
    ]);
    await secondRefresh;
    source.completeNext(<ExtensionPackageManifest>[
      _manifest(extensionId: 'modunote.first', packageName: 'first-demo'),
    ]);
    await firstRefresh;

    expect(
      controller.state.discoveryStatus,
      ExtensionDiscoveryLifecycleStatus.ready,
    );
    expect(controller.state.extensions.single.packageName, 'second-demo');
  });

  test('does not publish async discovery after disposal', () async {
    final _QueuedPackageSource source = _QueuedPackageSource();
    final ExtensionHostController controller = ExtensionHostController(
      discoveryService: ExtensionDiscoveryService(
        sources: <ExtensionPackageSource>[source],
        buildMode: ExtensionHostBuildMode.debug,
      ),
      enablementStore: MemoryExtensionEnablementStore(),
    );
    int notifications = 0;
    controller.addListener(() {
      notifications += 1;
    });

    final Future<void> refresh = controller.refresh();
    controller.dispose();
    source.completeNext(<ExtensionPackageManifest>[
      _manifest(extensionId: 'modunote.disposed', packageName: 'disposed-demo'),
    ]);
    await refresh;

    expect(notifications, 1);
    expect(controller.state.extensions, isEmpty);
  });
}

class _FailingEnablementStore implements ExtensionEnablementStore {
  _FailingEnablementStore({
    required ExtensionEnablementSnapshot initialSnapshot,
    required VoidCallback onSave,
  }) : _snapshot = initialSnapshot,
       _onSave = onSave;

  final ExtensionEnablementSnapshot _snapshot;
  final VoidCallback _onSave;

  @override
  ExtensionEnablementSnapshot load() {
    return _snapshot;
  }

  @override
  void save(ExtensionEnablementSnapshot snapshot) {
    _onSave();
    throw const FileSystemException('enablement write failed');
  }
}

Directory _writeExtension(
  Directory projectRoot, {
  required String extensionId,
  String commandHandler = 'widget',
}) {
  final Directory extensionRoot = Directory(
    '${projectRoot.path}/extensions/demo',
  )..createSync(recursive: true);
  final Directory htmlRoot = Directory('${extensionRoot.path}/dist')
    ..createSync(recursive: true);
  File(
    '${htmlRoot.path}/index.html',
  ).writeAsStringSync('<!doctype html><html><body></body></html>');
  File('${extensionRoot.path}/package.json').writeAsStringSync(
    jsonEncode(<String, Object?>{
      'name': 'modunote-demo',
      'version': '0.1.0',
      'moduNote': <String, Object?>{
        'id': extensionId,
        'displayName': 'Demo',
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': '$extensionId.panel',
              'title': 'Demo Panel',
              'placement': 'rightPanel',
              'html': 'dist/index.html',
            },
          ],
          'commands': <Object?>[
            <String, Object?>{
              'command': 'demo.start',
              'title': 'Start Demo',
              'handler': commandHandler,
            },
          ],
        },
        'capabilities': <String>['state:read:workspace.snapshot'],
      },
    }),
  );
  return extensionRoot;
}

ExtensionPackageManifest _manifest({
  required String extensionId,
  required String packageName,
}) {
  return ExtensionPackageManifest.fromJsonString(
    jsonEncode(<String, Object?>{
      'name': packageName,
      'version': '0.1.0',
      'moduNote': <String, Object?>{
        'id': extensionId,
        'displayName': 'Demo',
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': '$extensionId.panel',
              'title': 'Demo Panel',
              'placement': 'rightPanel',
              'html': 'dist/index.html',
            },
          ],
        },
        'capabilities': <String>['state:read:workspace.snapshot'],
      },
    }),
  );
}

class _StaticPackageSource implements ExtensionPackageSource {
  const _StaticPackageSource({required this.kind, required this.packages});

  @override
  final ExtensionPackageSourceKind kind;

  final List<ExtensionPackageManifest> packages;

  @override
  bool get isSupported {
    return true;
  }

  @override
  Future<ExtensionDiscoveryResult> discover() async {
    return ExtensionDiscoveryResult(
      extensions: packages,
      diagnostics: const <ExtensionDiagnostic>[],
    );
  }
}

class _QueuedPackageSource implements ExtensionPackageSource {
  final List<Completer<ExtensionDiscoveryResult>> _pending =
      <Completer<ExtensionDiscoveryResult>>[];

  @override
  ExtensionPackageSourceKind get kind {
    return ExtensionPackageSourceKind.projectLocal;
  }

  @override
  bool get isSupported {
    return true;
  }

  @override
  Future<ExtensionDiscoveryResult> discover() {
    final Completer<ExtensionDiscoveryResult> completer =
        Completer<ExtensionDiscoveryResult>();
    _pending.add(completer);
    return completer.future;
  }

  void completeNext(List<ExtensionPackageManifest> packages) {
    final Completer<ExtensionDiscoveryResult> completer = _pending.removeAt(0);
    _complete(completer, packages);
  }

  void completeLatest(List<ExtensionPackageManifest> packages) {
    final Completer<ExtensionDiscoveryResult> completer = _pending.removeLast();
    _complete(completer, packages);
  }

  void _complete(
    Completer<ExtensionDiscoveryResult> completer,
    List<ExtensionPackageManifest> packages,
  ) {
    completer.complete(
      ExtensionDiscoveryResult(
        extensions: packages,
        diagnostics: const <ExtensionDiagnostic>[],
      ),
    );
  }
}
