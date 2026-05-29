import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_archive_import_service.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_discovery.dart';
import 'package:modu_note/extensions/host/extension_enablement_store.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/widgets/extension_manager_panel.dart';

/// Verifies the extension manager panel UI state.
void main() {
  testWidgets('lists discovered extension panels and selects a panel row', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    final ExtensionHostController controller = await _controllerForProject(
      projectRoot,
      includeExtension: true,
    );
    addTearDown(controller.dispose);
    WorkbenchPanelContributionDescriptor? selectedPanel;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 320,
            child: ExtensionManagerPanel(
              controller: controller,
              panelDescriptors: _extensionPanelDescriptors(controller),
              onPanelSelected: (WorkbenchPanelContributionDescriptor panel) {
                selectedPanel = panel;
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('1 installed'), findsOneWidget);
    expect(find.text('Lecture Timer'), findsWidgets);
    expect(
      find.text('modunote.lecture-timer · 0.1.0 · Project local'),
      findsOneWidget,
    );
    expect(find.byType(Switch), findsNothing);

    await tester.tap(
      find.byKey(const Key('extension-panel-row-modunote.lecture-timer.panel')),
    );
    await tester.pumpAndSettle();

    expect(selectedPanel?.id, 'modunote.lecture-timer.panel');
    expect(controller.state.isEnabled('modunote.lecture-timer'), isTrue);
  });

  testWidgets('clicking a disabled extension enables it without selection', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-disabled-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    final ExtensionHostController controller = await _controllerForProject(
      projectRoot,
      includeExtension: true,
    );
    addTearDown(controller.dispose);
    await controller.setExtensionEnabled(
      'modunote.lecture-timer',
      isEnabled: false,
    );
    bool didSelectPanel = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 320,
            child: ExtensionManagerPanel(
              controller: controller,
              panelDescriptors: const <WorkbenchPanelContributionDescriptor>[],
              onPanelSelected: (WorkbenchPanelContributionDescriptor panel) {
                didSelectPanel = true;
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Lecture Timer'), findsOneWidget);
    expect(
      find.byKey(const Key('extension-status-modunote.lecture-timer')),
      findsOneWidget,
    );
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);

    await tester.tap(find.text('Lecture Timer'));
    await tester.pumpAndSettle();

    expect(didSelectPanel, isFalse);
    expect(controller.state.isEnabled('modunote.lecture-timer'), isTrue);
    expect(find.text('No panels available'), findsOneWidget);
  });

  testWidgets('keeps disabled extension visible when enablement fails', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-enable-failed-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    final ExtensionHostController controller =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: _ThrowingEnablementStore(
            initialSnapshot: ExtensionEnablementSnapshot(
              disabledExtensionIds: const <String>['modunote.lecture-timer'],
            ),
          ),
        );
    _writeExtension(projectRoot);
    await controller.refresh();
    addTearDown(controller.dispose);
    bool didSelectPanel = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 320,
            child: ExtensionManagerPanel(
              controller: controller,
              panelDescriptors: const <WorkbenchPanelContributionDescriptor>[],
              onPanelSelected: (WorkbenchPanelContributionDescriptor panel) {
                didSelectPanel = true;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(
      find.byKey(const Key('extension-status-row-modunote.lecture-timer')),
    );
    await tester.pumpAndSettle();

    expect(didSelectPanel, isFalse);
    expect(controller.state.isEnabled('modunote.lecture-timer'), isFalse);
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('extension-enablement-save-failed'), findsOneWidget);
  });

  testWidgets('shows rejected extension diagnostics', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-invalid-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    final Directory badExtension = Directory(
      '${projectRoot.path}/extensions/bad-extension',
    )..createSync(recursive: true);
    File('${badExtension.path}/package.json').writeAsStringSync('{bad json');
    final ExtensionHostController controller = await _controllerForProject(
      projectRoot,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 260,
            child: ExtensionManagerPanel(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('invalid-package-json'), findsOneWidget);
    expect(
      find.text('Extension package.json is not valid JSON.'),
      findsOneWidget,
    );
  });

  testWidgets('shows an empty state when no extensions are installed', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-empty-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    final ExtensionHostController controller = await _controllerForProject(
      projectRoot,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 180,
            child: ExtensionManagerPanel(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('No extensions installed'), findsOneWidget);
  });

  testWidgets('imports and uninstalls a user-installed extension', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-install-',
    );
    final Directory packageRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-manager-package-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
      packageRoot.deleteSync(recursive: true);
    });
    _writeInstalledPackage(packageRoot);
    final File archiveFile = File('${projectRoot.path}/installed.mnext')
      ..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    final InstalledExtensionStore installedStore = InstalledExtensionStore(
      rootDirectory: Directory('${projectRoot.path}/installed-store'),
    );
    final ExtensionHostController controller =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
          discoveryService: ExtensionDiscoveryService(
            sources: <ExtensionPackageSource>[
              InstalledExtensionPackageSource(
                store: installedStore,
                reservedIdentityResolver:
                    const _StaticReservedIdentityResolver(),
              ),
            ],
            buildMode: ExtensionHostBuildMode.debug,
          ),
          installedExtensionStore: installedStore,
          reservedIdentityResolver: const _StaticReservedIdentityResolver(),
        );
    await controller.refresh();
    addTearDown(controller.dispose);
    final _FakeImportService importService = _FakeImportService(archiveFile);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            height: 360,
            child: ExtensionManagerPanel(
              controller: controller,
              importService: importService,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('extension-import-button')));
    await tester.runAsync(_settleRealAsyncWork);
    await tester.pumpAndSettle();
    expect(importService.pickCount, 1);
    expect(find.text('Import Extension'), findsOneWidget);

    await tester.tap(find.byKey(const Key('extension-import-confirm-button')));
    await tester.runAsync(_settleRealAsyncWork);
    await tester.pumpAndSettle();

    expect(find.text('Installed Demo'), findsOneWidget);
    expect(
      find.text('modunote.installed-demo · 1.0.0 · Installed'),
      findsOneWidget,
    );

    _writeInstalledPackage(
      packageRoot,
      version: '1.1.0',
      capabilities: const <String>[
        'state:read:workspace.snapshot',
        'clipboard:write:image',
      ],
    );
    final File updateArchiveFile = File(
      '${projectRoot.path}/installed-v1-1.mnext',
    )..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    importService.archiveFile = updateArchiveFile;

    await tester.tap(find.byKey(const Key('extension-import-button')));
    await tester.runAsync(_settleRealAsyncWork);
    await tester.pumpAndSettle();

    expect(find.text('Update Extension'), findsOneWidget);
    expect(find.text('Current: 1.0.0'), findsOneWidget);
    expect(find.text('Update 1.0.0 to 1.1.0'), findsOneWidget);
    expect(
      find.text('New capabilities: clipboard:write:image'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('extension-import-confirm-button')));
    await tester.runAsync(_settleRealAsyncWork);
    await tester.pumpAndSettle();

    expect(
      find.text('modunote.installed-demo · 1.1.0 · Installed'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('extension-uninstall-modunote.installed-demo')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('extension-uninstall-confirm-button')),
    );
    await tester.runAsync(_settleRealAsyncWork);
    await tester.pumpAndSettle();

    expect(controller.state.extensions, isEmpty);
    expect(find.text('No extensions installed'), findsOneWidget);
  });
}

List<WorkbenchPanelContributionDescriptor> _extensionPanelDescriptors(
  ExtensionHostController controller,
) {
  final List<WorkbenchPanelContributionDescriptor> panels =
      <WorkbenchPanelContributionDescriptor>[];
  for (final WorkbenchContribution contribution
      in const ExtensionContributionAdapter().contributionsForPackages(
        controller.state.enabledExtensions,
      )) {
    final WorkbenchContributionDescriptor descriptor = contribution.descriptor;
    if (descriptor case final WorkbenchPanelContributionDescriptor panel) {
      panels.add(panel);
    }
  }
  return panels;
}

Future<ExtensionHostController> _controllerForProject(
  Directory projectRoot, {
  bool includeExtension = false,
}) async {
  if (includeExtension) {
    _writeExtension(projectRoot);
  }
  final ExtensionHostController controller =
      ExtensionHostController.projectLocal(
        projectRootPath: projectRoot.path,
        enablementStore: MemoryExtensionEnablementStore(),
      );
  await controller.refresh();
  return controller;
}

void _writeExtension(Directory projectRoot) {
  final Directory extensionRoot = Directory(
    '${projectRoot.path}/extensions/lecture-timer',
  )..createSync(recursive: true);
  final Directory htmlRoot = Directory('${extensionRoot.path}/dist/widget')
    ..createSync(recursive: true);
  File(
    '${htmlRoot.path}/index.html',
  ).writeAsStringSync('<!doctype html><html><body></body></html>');
  File(
    '${extensionRoot.path}/package.json',
  ).writeAsStringSync(jsonEncode(_packageJson()));
}

void _writeInstalledPackage(
  Directory packageRoot, {
  String version = '1.0.0',
  List<String> capabilities = const <String>['state:read:workspace.snapshot'],
}) {
  if (packageRoot.existsSync()) {
    packageRoot.deleteSync(recursive: true);
  }
  Directory('${packageRoot.path}/dist/widget').createSync(recursive: true);
  File('${packageRoot.path}/package.json').writeAsStringSync(
    jsonEncode(<String, Object?>{
      'name': 'modunote-installed-demo',
      'version': version,
      'moduNote': <String, Object?>{
        'id': 'modunote.installed-demo',
        'displayName': 'Installed Demo',
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': 'modunote.installed-demo.panel',
              'title': 'Installed Demo',
              'placement': 'rightPanel',
              'html': 'dist/widget/index.html',
            },
          ],
        },
        'capabilities': capabilities,
      },
    }),
  );
  File(
    '${packageRoot.path}/dist/widget/index.html',
  ).writeAsStringSync('<!doctype html><html><body></body></html>');
}

class _FakeImportService implements ExtensionArchiveImportService {
  _FakeImportService(this.archiveFile);

  File archiveFile;
  int pickCount = 0;

  @override
  bool get isSupported {
    return true;
  }

  @override
  Future<ExtensionArchiveImportResult?> pickArchive() async {
    pickCount += 1;
    return ExtensionArchiveImportResult(archiveFile: archiveFile);
  }
}

class _StaticReservedIdentityResolver
    implements ReservedExtensionIdentityResolver {
  const _StaticReservedIdentityResolver();

  @override
  Future<Set<String>> reservedExtensionIds() async {
    return const <String>{};
  }
}

Future<void> _settleRealAsyncWork() async {
  await Future<void>.delayed(const Duration(milliseconds: 25));
}

class _ThrowingEnablementStore implements ExtensionEnablementStore {
  _ThrowingEnablementStore({
    required ExtensionEnablementSnapshot initialSnapshot,
  }) : _snapshot = initialSnapshot;

  final ExtensionEnablementSnapshot _snapshot;

  @override
  ExtensionEnablementSnapshot load() {
    return _snapshot;
  }

  @override
  void save(ExtensionEnablementSnapshot snapshot) {
    throw const FileSystemException('enablement write failed');
  }
}

Map<String, Object?> _packageJson() {
  return <String, Object?>{
    'name': 'modunote-lecture-timer',
    'version': '0.1.0',
    'moduNote': <String, Object?>{
      'id': 'modunote.lecture-timer',
      'displayName': 'Lecture Timer',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': <String>['onWorkbenchReady'],
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': 'modunote.lecture-timer.panel',
            'title': 'Lecture Timer',
            'placement': 'rightPanel',
            'html': 'dist/widget/index.html',
          },
        ],
        'commands': <Object?>[
          <String, Object?>{
            'command': 'lecture-timer.start',
            'title': 'Start Timer',
            'handler': 'widget',
          },
        ],
      },
      'capabilities': <String>['state:read:workspace.snapshot'],
    },
  };
}
