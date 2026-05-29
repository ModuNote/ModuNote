import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Metadata keys attached to extension-provided workbench descriptors.
abstract final class ExtensionContributionMetadataKeys {
  /// Owning extension identifier.
  static const String extensionId = 'extensionId';

  /// Extension panel HTML asset path.
  static const String html = 'html';

  /// Extension command handler owner.
  static const String commandHandler = 'commandHandler';
}

/// Default order used to keep extension descriptors after first-party entries.
const int extensionContributionDefaultOrder = 1000;

/// Adapts extension manifest contributions into workbench descriptors.
class ExtensionContributionAdapter {
  /// Creates an extension contribution adapter.
  const ExtensionContributionAdapter();

  /// Creates workbench contributions for enabled extension packages.
  List<WorkbenchContribution> contributionsForPackages(
    Iterable<ExtensionPackageManifest> packages, {
    ExtensionContributionEnablementChecker? isExtensionEnabled,
    ExtensionContributionDiagnosticSink? diagnosticSink,
  }) {
    final List<WorkbenchContribution> contributions = <WorkbenchContribution>[];
    for (final ExtensionPackageManifest package in packages) {
      final ExtensionContributionEnablementChecker? enablementChecker =
          isExtensionEnabled;
      if (enablementChecker != null &&
          !enablementChecker(package.moduNote.id)) {
        continue;
      }
      contributions.addAll(
        contributionsFor(package, diagnosticSink: diagnosticSink),
      );
    }
    return List<WorkbenchContribution>.unmodifiable(contributions);
  }

  /// Creates workbench contributions for a parsed extension package.
  List<WorkbenchContribution> contributionsFor(
    ExtensionPackageManifest package, {
    ExtensionContributionDiagnosticSink? diagnosticSink,
  }) {
    final ModuNoteExtensionManifest manifest = package.moduNote;
    final List<WorkbenchContribution> contributions = <WorkbenchContribution>[
      for (final ExtensionPanelContribution panel
          in manifest.contributes.panels)
        WorkbenchContribution(
          descriptor: WorkbenchPanelContributionDescriptor(
            id: panel.id,
            title: panel.title,
            description: 'Extension panel from ${manifest.displayName}.',
            order: extensionContributionDefaultOrder,
            placementHints: <WorkbenchContributionPlacementHint>[
              panel.placement,
            ],
            metadata: <String, Object?>{
              ExtensionContributionMetadataKeys.extensionId: manifest.id,
              ExtensionContributionMetadataKeys.html: panel.html,
            },
          ),
        ),
      for (final ExtensionCommandContribution command
          in manifest.contributes.commands)
        if (_adaptCommandContribution(
              manifest: manifest,
              packageName: package.packageName,
              command: command,
              diagnosticSink: diagnosticSink,
            )
            case final WorkbenchContribution contribution)
          contribution,
    ];
    return List<WorkbenchContribution>.unmodifiable(contributions);
  }

  /// Registers extension contributions into a workbench registry.
  List<WorkbenchContributionRegistrationResult> registerPackage(
    ExtensionPackageManifest package,
    WorkbenchContributionRegistry registry, {
    ExtensionContributionDiagnosticSink? diagnosticSink,
  }) {
    return contributionsFor(
      package,
      diagnosticSink: diagnosticSink,
    ).map(registry.register).toList(growable: false);
  }

  /// Registers enabled extension packages into a workbench registry.
  List<WorkbenchContributionRegistrationResult> registerPackages(
    Iterable<ExtensionPackageManifest> packages,
    WorkbenchContributionRegistry registry, {
    ExtensionContributionEnablementChecker? isExtensionEnabled,
    ExtensionContributionDiagnosticSink? diagnosticSink,
  }) {
    return contributionsForPackages(
      packages,
      isExtensionEnabled: isExtensionEnabled,
      diagnosticSink: diagnosticSink,
    ).map(registry.register).toList(growable: false);
  }
}

/// Checks whether an extension may contribute workbench descriptors.
typedef ExtensionContributionEnablementChecker =
    bool Function(String extensionId);

/// Receives diagnostics from extension contribution adaptation.
typedef ExtensionContributionDiagnosticSink =
    void Function(ExtensionDiagnostic diagnostic);

WorkbenchContribution? _adaptCommandContribution({
  required ModuNoteExtensionManifest manifest,
  required String packageName,
  required ExtensionCommandContribution command,
  ExtensionContributionDiagnosticSink? diagnosticSink,
}) {
  switch (command.handler) {
    case ExtensionCommandHandler.host:
    case ExtensionCommandHandler.widget:
      return WorkbenchContribution(
        descriptor: WorkbenchCommandContributionDescriptor(
          id: '${manifest.id}.${command.id}',
          commandId: command.id,
          title: command.title,
          description: 'Extension command from ${manifest.displayName}.',
          order: extensionContributionDefaultOrder,
          metadata: <String, Object?>{
            ExtensionContributionMetadataKeys.extensionId: manifest.id,
            ExtensionContributionMetadataKeys.commandHandler:
                command.handler.manifestValue,
          },
        ),
      );
    case ExtensionCommandHandler.background:
      diagnosticSink?.call(
        ExtensionDiagnostic(
          extensionId: manifest.id,
          packageName: packageName,
          level: ExtensionDiagnosticLevel.warning,
          reason: 'unsupported-command-handler',
          message: 'Background extension command handlers are not supported.',
        ),
      );
      return null;
  }
}
