import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Verifies extension contribution adaptation into workbench descriptors.
void main() {
  test('adapts panels and commands with host-owned metadata', () {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final List<WorkbenchContribution> contributions =
        const ExtensionContributionAdapter().contributionsFor(package);

    expect(contributions, hasLength(3));
    final WorkbenchPanelContributionDescriptor rightPanel =
        contributions.first.descriptor as WorkbenchPanelContributionDescriptor;
    final WorkbenchCommandContributionDescriptor command =
        contributions[2].descriptor as WorkbenchCommandContributionDescriptor;
    final WorkbenchPanelContributionDescriptor bottomPanel =
        contributions[1].descriptor as WorkbenchPanelContributionDescriptor;

    expect(
      rightPanel.metadata[ExtensionContributionMetadataKeys.extensionId],
      'modunote.demo',
    );
    expect(rightPanel.placementHints, <WorkbenchContributionPlacementHint>[
      WorkbenchContributionPlacementHint.rightPanel,
    ]);
    expect(
      rightPanel.metadata[ExtensionContributionMetadataKeys.html],
      'dist/index.html',
    );
    expect(bottomPanel.placementHints, <WorkbenchContributionPlacementHint>[
      WorkbenchContributionPlacementHint.bottomPanel,
    ]);
    expect(command.commandId, 'demo.start');
    expect(
      command.metadata[ExtensionContributionMetadataKeys.commandHandler],
      'widget',
    );
  });

  test(
    'registers valid extension contributions into the workbench registry',
    () {
      final ExtensionPackageManifest package =
          ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
      final WorkbenchContributionRegistry registry =
          WorkbenchContributionRegistry();
      addTearDown(registry.dispose);

      final List<WorkbenchContributionRegistrationResult> results =
          const ExtensionContributionAdapter().registerPackage(
            package,
            registry,
          );

      expect(
        results.every(
          (WorkbenchContributionRegistrationResult result) => result.isAccepted,
        ),
        isTrue,
      );
      expect(registry.catalog.descriptors, hasLength(3));
    },
  );

  test('keeps deterministic registration order after first-party entries', () {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final WorkbenchContributionRegistry registry =
        WorkbenchContributionRegistry();
    addTearDown(registry.dispose);

    registry.register(
      const WorkbenchContribution(
        descriptor: WorkbenchPanelContributionDescriptor(
          id: 'first.party.panel',
          title: 'First Party',
        ),
      ),
    );
    const ExtensionContributionAdapter().registerPackage(package, registry);

    expect(
      registry.catalog.descriptors.map((
        WorkbenchContributionDescriptor descriptor,
      ) {
        return descriptor.id;
      }),
      <String>[
        'first.party.panel',
        'modunote.demo.panel',
        'modunote.demo.panel-bottom',
        'modunote.demo.demo.start',
      ],
    );
  });

  test('records diagnostics for reserved background command handlers', () {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson(commandHandler: 'background')),
        );
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];

    final List<WorkbenchContribution> contributions =
        const ExtensionContributionAdapter().contributionsFor(
          package,
          diagnosticSink: diagnostics.add,
        );

    expect(contributions, hasLength(2));
    expect(
      contributions.where((WorkbenchContribution contribution) {
        return contribution.descriptor.kind ==
            WorkbenchContributionKind.command;
      }),
      isEmpty,
    );
    expect(diagnostics.single.reason, 'unsupported-command-handler');
    expect(diagnostics.single.extensionId, 'modunote.demo');
    expect(diagnostics.single.packageName, 'modunote-demo');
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
            'title': 'Demo',
            'placement': 'rightPanel',
            'html': 'dist/index.html',
          },
          <String, Object?>{
            'id': 'modunote.demo.panel-bottom',
            'title': 'Demo Bottom',
            'placement': 'bottomPanel',
            'html': 'dist/bottom.html',
          },
        ],
        'commands': <Object?>[
          <String, Object?>{
            'command': 'demo.start',
            'title': 'Start',
            'handler': commandHandler,
          },
        ],
      },
      'capabilities': <String>['state:read:workspace.snapshot'],
    },
  };
}
