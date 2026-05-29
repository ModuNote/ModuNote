import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/workbench/runtime/runtime_platform_capability.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';

/// Stable command identifiers owned by the workspace contribution provider.
abstract final class WorkspaceContributionCommandIds {
  /// Undo the latest editor mutation.
  static const String undo = 'editor.history.undo';

  /// Redo the latest undone editor mutation.
  static const String redo = 'editor.history.redo';
}

/// Stable contribution identifiers owned by the workspace contribution provider.
abstract final class WorkspaceContributionIds {
  /// First-party inspector placeholder panel contribution.
  static const String inspectorPanel = 'modunote.panel.inspector';

  /// First-party script runtime console bottom-panel contribution.
  static const String runtimeConsolePanel = 'modunote.panel.runtime-console';

  /// First-party realtime collaboration panel contribution.
  static const String collaborationPanel = 'modunote.panel.collaboration';
}

/// Creates the default first-party workbench contribution catalog.
WorkbenchContributionCatalog createDefaultWorkspaceContributionCatalog() {
  return createWorkspaceContributionCatalog();
}

/// Selects the first-party right-panel before extension panel launchers.
WorkbenchPanelContributionDescriptor? selectPreferredAuxiliaryPanelContribution(
  WorkbenchContributionCatalog catalog,
) {
  return _firstPanelForPlacement(
        catalog,
        WorkbenchContributionPlacementHint.rightPanel,
      ) ??
      _firstExtensionPanelForPlacement(
        catalog,
        WorkbenchContributionPlacementHint.rightPanel,
      ) ??
      _firstPanelWithoutPlacement(catalog);
}

/// Creates the workbench contribution catalog for first-party and extensions.
WorkbenchContributionCatalog createWorkspaceContributionCatalog({
  Iterable<ExtensionPackageManifest> extensionPackages =
      const <ExtensionPackageManifest>[],
  ExtensionContributionEnablementChecker? isExtensionEnabled,
  ExtensionContributionDiagnosticSink? diagnosticSink,
  RuntimePlatformCapability? runtimePlatformCapability,
}) {
  final WorkbenchContributionRegistry registry =
      WorkbenchContributionRegistry();
  for (final WorkbenchContribution contribution
      in createDefaultWorkspaceContributions(
        runtimePlatformCapability: runtimePlatformCapability,
      )) {
    registry.register(contribution);
  }
  const ExtensionContributionAdapter().registerPackages(
    extensionPackages,
    registry,
    isExtensionEnabled: isExtensionEnabled,
    diagnosticSink: diagnosticSink,
  );
  return registry.catalog;
}

/// Creates first-party workspace contributions.
List<WorkbenchContribution> createDefaultWorkspaceContributions({
  RuntimePlatformCapability? runtimePlatformCapability,
}) {
  final RuntimePlatformCapability effectiveRuntimeCapability =
      runtimePlatformCapability ?? currentRuntimePlatformCapability();
  return <WorkbenchContribution>[
    const WorkbenchContribution(
      descriptor: WorkbenchPanelContributionDescriptor(
        id: WorkspaceContributionIds.inspectorPanel,
        title: 'Inspector',
        description: 'Workspace inspector placeholder panel.',
        order: 10,
        placementHints: <WorkbenchContributionPlacementHint>[
          WorkbenchContributionPlacementHint.rightPanel,
        ],
      ),
    ),
    if (effectiveRuntimeCapability.supportsProcessRuntime)
      const WorkbenchContribution(
        descriptor: WorkbenchPanelContributionDescriptor(
          id: WorkspaceContributionIds.runtimeConsolePanel,
          title: 'Runtime',
          description: 'Python and JavaScript runtime console.',
          order: 20,
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.bottomPanel,
          ],
        ),
      ),
    const WorkbenchContribution(
      descriptor: WorkbenchPanelContributionDescriptor(
        id: WorkspaceContributionIds.collaborationPanel,
        title: 'Collaboration',
        description: 'Realtime document collaboration session controls.',
        order: 30,
        placementHints: <WorkbenchContributionPlacementHint>[
          WorkbenchContributionPlacementHint.rightPanel,
        ],
      ),
    ),
    const WorkbenchContribution(
      descriptor: WorkbenchCommandContributionDescriptor(
        id: 'modunote.history.undo',
        commandId: WorkspaceContributionCommandIds.undo,
        title: 'Undo',
        description: 'Undo the latest editor mutation.',
        order: 100,
        placementHints: <WorkbenchContributionPlacementHint>[
          WorkbenchContributionPlacementHint.primaryToolbar,
        ],
      ),
    ),
    const WorkbenchContribution(
      descriptor: WorkbenchCommandContributionDescriptor(
        id: 'modunote.history.redo',
        commandId: WorkspaceContributionCommandIds.redo,
        title: 'Redo',
        description: 'Redo the latest undone editor mutation.',
        order: 101,
        placementHints: <WorkbenchContributionPlacementHint>[
          WorkbenchContributionPlacementHint.primaryToolbar,
        ],
      ),
    ),
  ];
}

/// Routes contribution command identifiers into workspace events.
class WorkspaceContributionCommandRouter {
  /// Creates a workspace contribution command router.
  const WorkspaceContributionCommandRouter();

  /// Returns the workspace event for a contribution command identifier.
  WorkspaceEvent? eventForCommandId(String commandId) {
    switch (commandId) {
      case WorkspaceContributionCommandIds.undo:
        return const WorkspaceUndoRequested();
      case WorkspaceContributionCommandIds.redo:
        return const WorkspaceRedoRequested();
      default:
        return null;
    }
  }
}

/// Routes workbench command descriptors through host or widget handlers.
class WorkspaceContributionCommandInvocationRouter {
  /// Creates a handler-aware contribution command invocation router.
  const WorkspaceContributionCommandInvocationRouter({
    required this.catalog,
    required this.commandRouter,
    this.widgetCommandDispatcher,
    this.diagnosticSink,
  });

  /// Active contribution catalog used to resolve command metadata.
  final WorkbenchContributionCatalog catalog;

  /// First-party public host command router.
  final WorkspaceContributionCommandRouter commandRouter;

  /// Dispatcher for widget-owned extension commands.
  final ExtensionWidgetCommandDispatcher? widgetCommandDispatcher;

  /// Optional diagnostic sink for rejected extension command invocations.
  final WorkspaceContributionDiagnosticSink? diagnosticSink;

  /// Routes a contribution command and reports its accepted side effect.
  WorkspaceContributionCommandInvocationResult invoke({
    required String commandId,
    Map<String, Object?> arguments = const <String, Object?>{},
  }) {
    final WorkbenchCommandContributionDescriptor? descriptor = catalog
        .commandByCommandId(commandId);
    if (descriptor == null) {
      return const WorkspaceContributionCommandInvocationResult.rejected(
        reason: 'command-not-found',
        message: 'Command contribution was not found.',
      );
    }
    final String? extensionId = _metadataString(
      descriptor,
      ExtensionContributionMetadataKeys.extensionId,
    );
    final String? handler = _metadataString(
      descriptor,
      ExtensionContributionMetadataKeys.commandHandler,
    );
    if (extensionId == null && handler == null) {
      return _invokeHostCommand(descriptor);
    }
    if (extensionId == null || handler == null) {
      return _rejectExtensionCommand(
        extensionId: extensionId ?? 'unknown',
        reason: 'invalid-command-metadata',
        message: 'Extension command metadata is incomplete.',
      );
    }
    switch (handler) {
      case 'host':
        return _invokeHostCommand(descriptor);
      case 'widget':
        return _invokeWidgetCommand(
          extensionId: extensionId,
          commandId: descriptor.commandId,
          arguments: arguments,
        );
      case 'background':
        return _rejectExtensionCommand(
          extensionId: extensionId,
          reason: 'unsupported-command-handler',
          message: 'Background command handlers are not supported.',
        );
      default:
        return _rejectExtensionCommand(
          extensionId: extensionId,
          reason: 'unsupported-command-handler',
          message: 'Extension command handler is not supported.',
        );
    }
  }

  WorkspaceContributionCommandInvocationResult _invokeHostCommand(
    WorkbenchCommandContributionDescriptor descriptor,
  ) {
    final WorkspaceEvent? event = commandRouter.eventForCommandId(
      descriptor.commandId,
    );
    if (event == null) {
      return const WorkspaceContributionCommandInvocationResult.rejected(
        reason: 'unsupported-host-command',
        message: 'Host command is not supported.',
      );
    }
    return WorkspaceContributionCommandInvocationResult.acceptedHost(
      commandId: descriptor.commandId,
      event: event,
    );
  }

  WorkspaceContributionCommandInvocationResult _invokeWidgetCommand({
    required String extensionId,
    required String commandId,
    required Map<String, Object?> arguments,
  }) {
    final ExtensionWidgetCommandDispatcher? dispatcher =
        widgetCommandDispatcher;
    if (dispatcher == null) {
      return _rejectExtensionCommand(
        extensionId: extensionId,
        reason: 'extension-widget-session-unavailable',
        message: 'No widget command dispatcher is available.',
      );
    }
    final ExtensionWidgetCommandDispatchResult dispatchResult = dispatcher
        .dispatchDetailed(
          extensionId: extensionId,
          commandId: commandId,
          arguments: arguments,
        );
    if (!dispatchResult.isAccepted) {
      return _rejectExtensionCommand(
        extensionId: extensionId,
        reason: dispatchResult.reason ?? 'extension-command-rejected',
        message: dispatchResult.message ?? 'Extension command was rejected.',
      );
    }
    return WorkspaceContributionCommandInvocationResult.acceptedWidget(
      extensionId: extensionId,
      commandId: commandId,
    );
  }

  WorkspaceContributionCommandInvocationResult _rejectExtensionCommand({
    required String extensionId,
    required String reason,
    required String message,
  }) {
    diagnosticSink?.call(
      ExtensionDiagnostic(
        extensionId: extensionId,
        level: ExtensionDiagnosticLevel.warning,
        reason: reason,
        message: message,
      ),
    );
    return WorkspaceContributionCommandInvocationResult.rejected(
      reason: reason,
      message: message,
    );
  }
}

/// Receives command invocation diagnostics from the workbench router.
typedef WorkspaceContributionDiagnosticSink =
    void Function(ExtensionDiagnostic diagnostic);

/// Handler-aware workbench command invocation result.
class WorkspaceContributionCommandInvocationResult {
  /// Creates a host-command accepted invocation result.
  const WorkspaceContributionCommandInvocationResult.acceptedHost({
    required this.commandId,
    required WorkspaceEvent this.event,
  }) : isAccepted = true,
       handler = 'host',
       extensionId = null,
       reason = null,
       message = null;

  /// Creates a widget-command accepted invocation result.
  const WorkspaceContributionCommandInvocationResult.acceptedWidget({
    required this.extensionId,
    required this.commandId,
  }) : isAccepted = true,
       handler = 'widget',
       event = null,
       reason = null,
       message = null;

  /// Creates a rejected invocation result.
  const WorkspaceContributionCommandInvocationResult.rejected({
    required this.reason,
    required this.message,
  }) : isAccepted = false,
       handler = null,
       extensionId = null,
       commandId = null,
       event = null;

  /// Whether command routing was accepted.
  final bool isAccepted;

  /// Handler that accepted the command.
  final String? handler;

  /// Owning extension id for widget commands.
  final String? extensionId;

  /// Routed command id.
  final String? commandId;

  /// Workspace event for accepted host commands.
  final WorkspaceEvent? event;

  /// Stable rejection reason.
  final String? reason;

  /// Redacted rejection message.
  final String? message;
}

WorkbenchPanelContributionDescriptor? _firstExtensionPanelForPlacement(
  WorkbenchContributionCatalog catalog,
  WorkbenchContributionPlacementHint placement,
) {
  for (final WorkbenchPanelContributionDescriptor panel in _panelDescriptors(
    catalog,
  )) {
    if (panel.placementHints.contains(placement) &&
        panel.metadata[ExtensionContributionMetadataKeys.extensionId]
            is String &&
        panel.metadata[ExtensionContributionMetadataKeys.html] is String) {
      return panel;
    }
  }
  return null;
}

WorkbenchPanelContributionDescriptor? _firstPanelForPlacement(
  WorkbenchContributionCatalog catalog,
  WorkbenchContributionPlacementHint placement,
) {
  for (final WorkbenchPanelContributionDescriptor panel in _panelDescriptors(
    catalog,
  )) {
    if (panel.placementHints.contains(placement)) {
      return panel;
    }
  }
  return null;
}

WorkbenchPanelContributionDescriptor? _firstPanelWithoutPlacement(
  WorkbenchContributionCatalog catalog,
) {
  for (final WorkbenchPanelContributionDescriptor panel in _panelDescriptors(
    catalog,
  )) {
    if (panel.placementHints.isEmpty) {
      return panel;
    }
  }
  return null;
}

List<WorkbenchPanelContributionDescriptor> _panelDescriptors(
  WorkbenchContributionCatalog catalog,
) {
  return <WorkbenchPanelContributionDescriptor>[
    for (final WorkbenchContributionDescriptor descriptor
        in catalog.descriptorsOfKind(WorkbenchContributionKind.panel))
      if (descriptor case final WorkbenchPanelContributionDescriptor panel)
        panel,
  ];
}

String? _metadataString(
  WorkbenchContributionDescriptor descriptor,
  String key,
) {
  final Object? value = descriptor.metadata[key];
  return value is String && value.isNotEmpty ? value : null;
}
