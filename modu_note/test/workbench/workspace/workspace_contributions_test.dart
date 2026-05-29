import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/workbench/runtime/runtime_platform_capability.dart';
import 'package:modu_note/workbench/workspace/workspace_contributions.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';

/// Verifies first-party workspace contribution provider behavior.
void main() {
  test('provides undo and redo command contributions', () {
    final WorkbenchContributionCatalog catalog =
        createDefaultWorkspaceContributionCatalog();

    final WorkbenchCommandContributionDescriptor? undoContribution = catalog
        .commandByCommandId(WorkspaceContributionCommandIds.undo);
    final WorkbenchCommandContributionDescriptor? redoContribution = catalog
        .commandByCommandId(WorkspaceContributionCommandIds.redo);

    expect(undoContribution?.title, 'Undo');
    expect(redoContribution?.title, 'Redo');
    expect(catalog.descriptors, hasLength(5));
  });

  test('provides first-party panel contributions', () {
    final WorkbenchContributionCatalog catalog =
        createDefaultWorkspaceContributionCatalog();
    final List<WorkbenchContributionDescriptor> panels = catalog
        .descriptorsOfKind(WorkbenchContributionKind.panel);

    expect(panels, hasLength(3));
    expect(
      panels.map((WorkbenchContributionDescriptor panel) {
        return panel.id;
      }),
      containsAll(<String>[
        WorkspaceContributionIds.inspectorPanel,
        WorkspaceContributionIds.runtimeConsolePanel,
        WorkspaceContributionIds.collaborationPanel,
      ]),
    );
  });

  test('hides runtime console when process runtime is unavailable', () {
    final WorkbenchContributionCatalog catalog =
        createWorkspaceContributionCatalog(
          runtimePlatformCapability: const RuntimePlatformCapability(
            supportsProcessRuntime: false,
          ),
        );

    expect(
      catalog.descriptors.map((WorkbenchContributionDescriptor descriptor) {
        return descriptor.id;
      }),
      isNot(contains(WorkspaceContributionIds.runtimeConsolePanel)),
    );
  });

  test('routes history contribution commands into workspace events', () {
    const WorkspaceContributionCommandRouter router =
        WorkspaceContributionCommandRouter();

    expect(
      router.eventForCommandId(WorkspaceContributionCommandIds.undo),
      isA<WorkspaceUndoRequested>(),
    );
    expect(
      router.eventForCommandId(WorkspaceContributionCommandIds.redo),
      isA<WorkspaceRedoRequested>(),
    );
    expect(router.eventForCommandId('unknown.command'), isNull);
  });

  test(
    'includes enabled extension contributions after first-party entries',
    () {
      final ExtensionPackageManifest extension =
          ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
      final WorkbenchContributionCatalog catalog =
          createWorkspaceContributionCatalog(
            extensionPackages: <ExtensionPackageManifest>[extension],
            isExtensionEnabled: (String extensionId) => true,
          );

      expect(catalog.commandByCommandId('demo.start')?.title, 'Start Demo');
      expect(
        catalog.descriptors.map((WorkbenchContributionDescriptor descriptor) {
          return descriptor.id;
        }),
        <String>[
          WorkspaceContributionIds.inspectorPanel,
          WorkspaceContributionIds.runtimeConsolePanel,
          WorkspaceContributionIds.collaborationPanel,
          'modunote.history.undo',
          'modunote.history.redo',
          'modunote.demo.panel',
          'modunote.demo.demo.start',
        ],
      );
    },
  );

  test('excludes disabled extension contributions from the catalog', () {
    final ExtensionPackageManifest extension =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final WorkbenchContributionCatalog catalog =
        createWorkspaceContributionCatalog(
          extensionPackages: <ExtensionPackageManifest>[extension],
          isExtensionEnabled: (String extensionId) => false,
        );

    expect(catalog.commandByCommandId('demo.start'), isNull);
    expect(
      catalog.descriptors.map((WorkbenchContributionDescriptor descriptor) {
        return descriptor.id;
      }),
      isNot(contains('modunote.demo.panel')),
    );
  });

  test('keeps the first-party inspector as the preferred right panel', () {
    final ExtensionPackageManifest extension =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final WorkbenchContributionCatalog catalog =
        createWorkspaceContributionCatalog(
          extensionPackages: <ExtensionPackageManifest>[extension],
          isExtensionEnabled: (String extensionId) => true,
        );

    expect(
      selectPreferredAuxiliaryPanelContribution(catalog)?.id,
      WorkspaceContributionIds.inspectorPanel,
    );
  });

  test('routes host command descriptors to workspace events', () {
    final WorkbenchContributionCatalog catalog =
        createDefaultWorkspaceContributionCatalog();
    final WorkspaceContributionCommandInvocationRouter router =
        WorkspaceContributionCommandInvocationRouter(
          catalog: catalog,
          commandRouter: const WorkspaceContributionCommandRouter(),
        );

    final WorkspaceContributionCommandInvocationResult result = router.invoke(
      commandId: WorkspaceContributionCommandIds.undo,
    );

    expect(result.isAccepted, isTrue);
    expect(result.handler, 'host');
    expect(result.event, isA<WorkspaceUndoRequested>());
  });

  test(
    'routes widget-owned extension command descriptors to active sessions',
    () async {
      final ExtensionPackageManifest extension =
          ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
      final WorkbenchContributionCatalog catalog =
          createWorkspaceContributionCatalog(
            extensionPackages: <ExtensionPackageManifest>[extension],
            isExtensionEnabled: (String extensionId) => true,
          );
      final ExtensionWidgetSessionRegistry registry =
          ExtensionWidgetSessionRegistry();
      addTearDown(registry.dispose);
      final ExtensionWidgetSession session = registry.createSession(
        extensionId: 'modunote.demo',
        panelId: 'modunote.demo.panel',
      );
      final Future<Object> nextMessage = session.messages.first;
      final WorkspaceContributionCommandInvocationRouter router =
          WorkspaceContributionCommandInvocationRouter(
            catalog: catalog,
            commandRouter: const WorkspaceContributionCommandRouter(),
            widgetCommandDispatcher: ExtensionWidgetCommandDispatcher(
              sessionRegistry: registry,
              isExtensionEnabled: (String extensionId) => true,
            ),
          );

      final WorkspaceContributionCommandInvocationResult result = router.invoke(
        commandId: 'demo.start',
        arguments: <String, Object?>{'source': 'test'},
      );
      final Object message = await nextMessage;

      expect(result.isAccepted, isTrue);
      expect(result.handler, 'widget');
      expect(result.extensionId, 'modunote.demo');
      expect(message, isNotNull);
    },
  );

  test('rejects widget-owned extension commands without an active session', () {
    final ExtensionPackageManifest extension =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final WorkbenchContributionCatalog catalog =
        createWorkspaceContributionCatalog(
          extensionPackages: <ExtensionPackageManifest>[extension],
          isExtensionEnabled: (String extensionId) => true,
        );
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    final WorkspaceContributionCommandInvocationRouter router =
        WorkspaceContributionCommandInvocationRouter(
          catalog: catalog,
          commandRouter: const WorkspaceContributionCommandRouter(),
          widgetCommandDispatcher: ExtensionWidgetCommandDispatcher(
            sessionRegistry: registry,
            isExtensionEnabled: (String extensionId) => true,
          ),
          diagnosticSink: diagnostics.add,
        );

    final WorkspaceContributionCommandInvocationResult result = router.invoke(
      commandId: 'demo.start',
    );

    expect(result.isAccepted, isFalse);
    expect(result.reason, 'extension-widget-session-unavailable');
    expect(diagnostics.single.reason, 'extension-widget-session-unavailable');
  });

  test('keeps background command handlers out of the active catalog', () {
    final ExtensionPackageManifest extension =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson(commandHandler: 'background')),
        );
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    final WorkbenchContributionCatalog catalog =
        createWorkspaceContributionCatalog(
          extensionPackages: <ExtensionPackageManifest>[extension],
          isExtensionEnabled: (String extensionId) => true,
          diagnosticSink: diagnostics.add,
        );

    expect(catalog.commandByCommandId('demo.start'), isNull);
    expect(diagnostics.single.reason, 'unsupported-command-handler');
  });
}

Map<String, Object?> _packageJson({String commandHandler = 'widget'}) {
  return <String, Object?>{
    'name': 'modunote-demo',
    'version': '0.1.0',
    'moduNote': <String, Object?>{
      'id': 'modunote.demo',
      'displayName': 'Demo',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': <String>['onWorkbenchReady'],
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': 'modunote.demo.panel',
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
  };
}
