import 'dart:async';

import 'package:flutter/material.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_archive_import_service.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/host/extension_package_source_kind.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_panel_renderer.dart';

/// Workbench-facing manager for discovered side-loaded extensions.
class ExtensionManagerPanel extends StatelessWidget {
  /// Creates an extension manager panel.
  const ExtensionManagerPanel({
    super.key,
    required this.controller,
    this.panelDescriptors = const <WorkbenchPanelContributionDescriptor>[],
    this.importService = const FilePickerExtensionArchiveImportService(),
    this.onPanelSelected,
  });

  /// Host-owned extension state and actions.
  final ExtensionHostController controller;

  /// Enabled extension panel descriptors available for selection.
  final List<WorkbenchPanelContributionDescriptor> panelDescriptors;

  /// Platform service used to import installed extension archives.
  final ExtensionArchiveImportService importService;

  /// Called when the user selects an enabled extension panel row.
  final ValueChanged<WorkbenchPanelContributionDescriptor>? onPanelSelected;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        return _ExtensionManagerPanelBody(
          controller: controller,
          panelDescriptors: panelDescriptors,
          importService: importService,
          onPanelSelected: onPanelSelected,
        );
      },
    );
  }
}

class _ExtensionManagerPanelBody extends StatelessWidget {
  const _ExtensionManagerPanelBody({
    required this.controller,
    required this.panelDescriptors,
    required this.importService,
    required this.onPanelSelected,
  });

  final ExtensionHostController controller;
  final List<WorkbenchPanelContributionDescriptor> panelDescriptors;
  final ExtensionArchiveImportService importService;
  final ValueChanged<WorkbenchPanelContributionDescriptor>? onPanelSelected;

  @override
  Widget build(BuildContext context) {
    final ExtensionHostState state = controller.state;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<ExtensionPackageManifest> extensions = state.extensions;
    final List<ExtensionDiagnostic> diagnostics =
        state.discoveryResult.diagnostics;
    final Map<String, List<WorkbenchPanelContributionDescriptor>>
    panelsByExtension = _panelsByExtensionId(panelDescriptors);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(Icons.extension, size: 18, color: Color(0xFF38423D)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Extensions',
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${extensions.length} installed',
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: const Color(0xFF5F6D66),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (controller.canManageInstalledExtensions &&
                importService.isSupported) ...<Widget>[
              const SizedBox(width: 4),
              IconButton(
                key: const Key('extension-import-button'),
                tooltip: 'Import extension',
                icon: const Icon(Icons.file_upload_outlined, size: 18),
                onPressed: () {
                  unawaited(_importExtension(context));
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: extensions.isEmpty && diagnostics.isEmpty
              ? const _ExtensionManagerEmptyState()
              : ListView(
                  key: const Key('extension-manager-list'),
                  padding: EdgeInsets.zero,
                  children: <Widget>[
                    for (final ExtensionPackageManifest extension in extensions)
                      ..._tilesForExtension(
                        extension: extension,
                        isEnabled: state.isEnabled(extension.moduNote.id),
                        isEnablementPending: state.isEnablementPending(
                          extension.moduNote.id,
                        ),
                        onUninstallRequested:
                            extension.sourceKind ==
                                ExtensionPackageSourceKind.installed
                            ? () {
                                unawaited(
                                  _confirmUninstall(context, extension),
                                );
                              }
                            : null,
                        panelDescriptors:
                            panelsByExtension[extension.moduNote.id] ??
                            const <WorkbenchPanelContributionDescriptor>[],
                      ),
                    for (final ExtensionDiagnostic diagnostic in diagnostics)
                      _ExtensionDiagnosticTile(diagnostic: diagnostic),
                  ],
                ),
        ),
      ],
    );
  }

  List<Widget> _tilesForExtension({
    required ExtensionPackageManifest extension,
    required bool isEnabled,
    required bool isEnablementPending,
    required VoidCallback? onUninstallRequested,
    required List<WorkbenchPanelContributionDescriptor> panelDescriptors,
  }) {
    if (!isEnabled || panelDescriptors.isEmpty) {
      return <Widget>[
        _ExtensionStatusTile(
          extension: extension,
          isEnabled: isEnabled,
          isEnablementPending: isEnablementPending,
          onUninstallRequested: onUninstallRequested,
          onEnableRequested: isEnabled || isEnablementPending
              ? null
              : () {
                  unawaited(
                    controller.setExtensionEnabled(
                      extension.moduNote.id,
                      isEnabled: true,
                    ),
                  );
                },
        ),
      ];
    }
    return <Widget>[
      for (final WorkbenchPanelContributionDescriptor panel in panelDescriptors)
        _ExtensionPanelListTile(
          extension: extension,
          panelDescriptor: panel,
          onUninstallRequested: onUninstallRequested,
          onSelected: onPanelSelected == null
              ? null
              : () {
                  onPanelSelected!(panel);
                },
        ),
    ];
  }

  Future<void> _importExtension(BuildContext context) async {
    final ExtensionArchiveImportResult? importResult = await importService
        .pickArchive();
    if (!context.mounted || importResult == null) {
      return;
    }
    try {
      final InstalledExtensionInstallPlan plan = await controller
          .prepareInstalledExtensionArchive(importResult.archiveFile);
      if (!context.mounted) {
        return;
      }
      final bool confirmed = await _showInstallConfirmation(context, plan);
      if (!confirmed) {
        return;
      }
      await controller.commitInstalledExtensionPlan(
        plan,
        allowReplacement: true,
      );
    } on ExtensionArchiveImportException catch (error) {
      if (!context.mounted) {
        return;
      }
      _showSnackBar(context, error.message);
    } on InstalledExtensionStoreException catch (error) {
      if (!context.mounted) {
        return;
      }
      _showSnackBar(context, error.message);
    } on Object {
      if (!context.mounted) {
        return;
      }
      _showSnackBar(context, 'Extension import failed.');
    }
  }

  Future<bool> _showInstallConfirmation(
    BuildContext context,
    InstalledExtensionInstallPlan plan,
  ) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        final ExtensionPackageManifest package = plan.package;
        return AlertDialog(
          title: Text(_installConfirmationTitle(plan)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(package.moduNote.displayName),
              const SizedBox(height: 6),
              Text('${package.moduNote.id} · ${package.packageVersion}'),
              if (plan.existingRecord != null) ...<Widget>[
                const SizedBox(height: 6),
                Text('Current: ${plan.existingRecord!.packageVersion}'),
                const SizedBox(height: 6),
                Text(_installDecisionSummary(plan)),
              ],
              const SizedBox(height: 6),
              Text('Source: ${plan.sourceFilename}'),
              const SizedBox(height: 6),
              Text(
                'Capabilities: ${_capabilityLabel(package.moduNote.capabilities.values)}',
              ),
              if (plan.addedCapabilities.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'New capabilities: ${_capabilityLabel(plan.addedCapabilities)}',
                ),
              ],
              if (plan.removedCapabilities.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'Removed capabilities: ${_capabilityLabel(plan.removedCapabilities)}',
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('extension-import-confirm-button'),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: Text(_installConfirmationActionLabel(plan)),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<void> _confirmUninstall(
    BuildContext context,
    ExtensionPackageManifest extension,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Uninstall Extension'),
          content: Text(extension.moduNote.displayName),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('extension-uninstall-confirm-button'),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: const Text('Uninstall'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await controller.uninstallInstalledExtension(extension.moduNote.id);
    }
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _installConfirmationTitle(InstalledExtensionInstallPlan plan) {
    switch (plan.decision) {
      case InstalledExtensionInstallDecision.install:
        return 'Import Extension';
      case InstalledExtensionInstallDecision.update:
        return 'Update Extension';
      case InstalledExtensionInstallDecision.replaceSameVersion:
        return 'Replace Extension';
    }
  }

  String _installConfirmationActionLabel(InstalledExtensionInstallPlan plan) {
    switch (plan.decision) {
      case InstalledExtensionInstallDecision.install:
        return 'Import';
      case InstalledExtensionInstallDecision.update:
        return 'Update';
      case InstalledExtensionInstallDecision.replaceSameVersion:
        return 'Replace';
    }
  }

  String _installDecisionSummary(InstalledExtensionInstallPlan plan) {
    switch (plan.decision) {
      case InstalledExtensionInstallDecision.install:
        return 'New extension install';
      case InstalledExtensionInstallDecision.update:
        return 'Update ${plan.existingRecord?.packageVersion} to ${plan.package.packageVersion}';
      case InstalledExtensionInstallDecision.replaceSameVersion:
        return 'Replace same-version package content';
    }
  }

  String _capabilityLabel(Set<String> capabilities) {
    final List<String> sorted = capabilities.toList(growable: false)..sort();
    if (sorted.isEmpty) {
      return 'none';
    }
    return sorted.join(', ');
  }
}

class _ExtensionPanelListTile extends StatelessWidget {
  const _ExtensionPanelListTile({
    required this.extension,
    required this.panelDescriptor,
    required this.onUninstallRequested,
    required this.onSelected,
  });

  final ExtensionPackageManifest extension;
  final WorkbenchPanelContributionDescriptor panelDescriptor;
  final VoidCallback? onUninstallRequested;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ModuNoteExtensionManifest manifest = extension.moduNote;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('extension-panel-row-${panelDescriptor.id}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onSelected,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        manifest.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        panelDescriptor.title,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF38423D),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${manifest.id} · ${extension.packageVersion}'
                        ' · ${extension.sourceKind.label}',
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF5F6D66),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: onSelected == null
                      ? const Color(0xFF9AA39E)
                      : const Color(0xFF38423D),
                ),
                if (onUninstallRequested != null)
                  IconButton(
                    key: Key('extension-uninstall-${manifest.id}'),
                    tooltip: 'Uninstall extension',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: onUninstallRequested,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExtensionStatusTile extends StatelessWidget {
  const _ExtensionStatusTile({
    required this.extension,
    required this.isEnabled,
    required this.isEnablementPending,
    required this.onUninstallRequested,
    required this.onEnableRequested,
  });

  final ExtensionPackageManifest extension;
  final bool isEnabled;
  final bool isEnablementPending;
  final VoidCallback? onUninstallRequested;
  final VoidCallback? onEnableRequested;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ModuNoteExtensionManifest manifest = extension.moduNote;
    final String status = isEnabled
        ? 'No panels available'
        : isEnablementPending
        ? 'Enabling...'
        : 'Disabled';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('extension-status-row-${manifest.id}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onEnableRequested,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        manifest.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${manifest.id} · ${extension.packageVersion}'
                        ' · ${extension.sourceKind.label}',
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF5F6D66),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  status,
                  key: Key('extension-status-${manifest.id}'),
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF5F6D66),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (onUninstallRequested != null)
                  IconButton(
                    key: Key('extension-uninstall-${manifest.id}'),
                    tooltip: 'Uninstall extension',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: onUninstallRequested,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExtensionDiagnosticTile extends StatelessWidget {
  const _ExtensionDiagnosticTile({required this.diagnostic});

  final ExtensionDiagnostic diagnostic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.error_outline, size: 18, color: Color(0xFF9B3A2F)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  diagnostic.reason,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF9B3A2F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  diagnostic.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF5F6D66),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtensionManagerEmptyState extends StatelessWidget {
  const _ExtensionManagerEmptyState();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Text(
        'No extensions installed',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: const Color(0xFF5F6D66),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

Map<String, List<WorkbenchPanelContributionDescriptor>> _panelsByExtensionId(
  List<WorkbenchPanelContributionDescriptor> panelDescriptors,
) {
  final Map<String, List<WorkbenchPanelContributionDescriptor>> panelsById =
      <String, List<WorkbenchPanelContributionDescriptor>>{};
  for (final WorkbenchPanelContributionDescriptor panel in panelDescriptors) {
    final String? extensionId = extensionIdForPanelDescriptor(panel);
    if (extensionId == null) {
      continue;
    }
    panelsById
        .putIfAbsent(extensionId, () {
          return <WorkbenchPanelContributionDescriptor>[];
        })
        .add(panel);
  }
  return panelsById;
}
