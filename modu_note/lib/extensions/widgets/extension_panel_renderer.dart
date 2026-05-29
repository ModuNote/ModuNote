import 'dart:async';

import 'package:flutter/material.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/bridge/extension_workspace_snapshot.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/extensions/widgets/html_extension_widget_host.dart';

/// Host-backed services exposed to a rendered extension panel bridge.
class ExtensionPanelBridgeContext {
  /// Creates an extension panel bridge context.
  const ExtensionPanelBridgeContext({
    this.commandExecutor,
    this.snapshotReader,
    this.regionScreenshotRequester,
    this.imageClipboardWriter,
    this.externalUrlOpener,
    this.publicEvents,
    this.diagnosticSink,
  });

  /// Creates a bridge context backed by one active editor controller.
  factory ExtensionPanelBridgeContext.forController({
    required InkEditorController controller,
    ExtensionHostCommandExecutor? commandExecutor,
    ExtensionRegionScreenshotRequester? regionScreenshotRequester,
    ExtensionImageClipboardWriter? imageClipboardWriter,
    ExtensionExternalUrlOpener? externalUrlOpener,
    ExtensionDiagnosticSink? diagnosticSink,
  }) {
    return ExtensionPanelBridgeContext(
      commandExecutor: commandExecutor,
      snapshotReader: ExtensionWorkspaceSnapshotReader(
        controller: controller,
      ).readSnapshot,
      regionScreenshotRequester: regionScreenshotRequester,
      imageClipboardWriter: imageClipboardWriter,
      externalUrlOpener: externalUrlOpener,
      publicEvents: controller.publicEvents,
      diagnosticSink: diagnosticSink,
    );
  }

  /// Executes approved public host commands.
  final ExtensionHostCommandExecutor? commandExecutor;

  /// Reads approved workspace snapshot fields.
  final ExtensionSnapshotReader? snapshotReader;

  /// Requests user-selected editor region screenshots.
  final ExtensionRegionScreenshotRequester? regionScreenshotRequester;

  /// Prepares captured screenshots for image handoff.
  final ExtensionImageClipboardWriter? imageClipboardWriter;

  /// Opens approved external URLs outside the trusted widget.
  final ExtensionExternalUrlOpener? externalUrlOpener;

  /// Public editor events available to authorized widget subscriptions.
  final Stream<InkEditorPublicEvent>? publicEvents;

  /// Records redacted extension diagnostics.
  final ExtensionDiagnosticSink? diagnosticSink;
}

/// Resolves selected extension panel descriptors into hosted Flutter widgets.
class ExtensionPanelRenderer extends StatefulWidget {
  /// Creates an extension panel renderer.
  const ExtensionPanelRenderer({
    super.key,
    required this.descriptor,
    required this.extensionHostController,
    required this.bridgeContext,
    this.widgetHost,
  });

  /// Selected workbench panel descriptor.
  final WorkbenchPanelContributionDescriptor descriptor;

  /// Host controller that owns extension state and widget sessions.
  final ExtensionHostController extensionHostController;

  /// Narrow host services exposed through the extension bridge.
  final ExtensionPanelBridgeContext bridgeContext;

  /// Concrete widget host used to render the resolved panel.
  final ExtensionWidgetHost? widgetHost;

  @override
  State<ExtensionPanelRenderer> createState() {
    return _ExtensionPanelRendererState();
  }
}

class _ExtensionPanelRendererState extends State<ExtensionPanelRenderer> {
  ExtensionBridge? _bridge;
  ExtensionWidgetBuildRequest? _request;
  ExtensionWidgetSession? _activeSession;

  @override
  void initState() {
    super.initState();
    _configureRequest();
  }

  @override
  void didUpdateWidget(ExtensionPanelRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hasSamePanelDescriptor(oldWidget.descriptor, widget.descriptor) &&
        oldWidget.extensionHostController == widget.extensionHostController &&
        oldWidget.widgetHost == widget.widgetHost) {
      return;
    }
    _disposeActiveRequest();
    _configureRequest();
  }

  @override
  Widget build(BuildContext context) {
    final ExtensionWidgetBuildRequest? request = _request;
    if (request == null) {
      return _ExtensionPanelUnavailable(descriptor: widget.descriptor);
    }
    return ExtensionWidgetResolver(
      host: widget.widgetHost ?? const HtmlExtensionWidgetHost(),
    ).resolve(request);
  }

  @override
  void dispose() {
    _disposeActiveRequest();
    super.dispose();
  }

  void _configureRequest() {
    final _ResolvedExtensionPanel? resolvedPanel = _resolvePanel();
    if (resolvedPanel == null) {
      return;
    }
    final ExtensionWidgetSession session = widget
        .extensionHostController
        .sessionRegistry
        .createSession(
          extensionId: resolvedPanel.package.moduNote.id,
          panelId: resolvedPanel.panel.id,
        );
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: resolvedPanel.package.moduNote.id,
      capabilities: resolvedPanel.package.moduNote.capabilities,
      commandExecutor: widget.bridgeContext.commandExecutor,
      publicEvents: widget.bridgeContext.publicEvents,
      hostMessageSink: session.deliver,
      snapshotReader: widget.bridgeContext.snapshotReader,
      regionScreenshotRequester: widget.bridgeContext.regionScreenshotRequester,
      imageClipboardWriter: widget.bridgeContext.imageClipboardWriter,
      externalUrlOpener: widget.bridgeContext.externalUrlOpener,
      diagnosticSink:
          widget.bridgeContext.diagnosticSink ??
          widget.extensionHostController.recordDiagnostic,
      hostCommandReadySink: () {
        session.markCommandHandlerReady();
        widget.extensionHostController.publishWidgetSessionState();
      },
      hostCommandUnavailableSink: () {
        session.markCommandHandlerUnavailable();
        widget.extensionHostController.publishWidgetSessionState();
      },
      isExtensionEnabled: widget.extensionHostController.isExtensionEnabled,
    );
    _activeSession = session;
    _bridge = bridge;
    _request = ExtensionWidgetBuildRequest(
      package: resolvedPanel.package,
      panel: resolvedPanel.panel,
      session: session,
      bridge: bridge,
    );
    _scheduleSessionStatePublish();
  }

  _ResolvedExtensionPanel? _resolvePanel() {
    final String? extensionId = extensionIdForPanelDescriptor(
      widget.descriptor,
    );
    final String? html = htmlAssetForPanelDescriptor(widget.descriptor);
    if (extensionId == null || html == null) {
      _recordDiagnostic(
        extensionId: extensionId ?? 'unknown',
        reason: 'invalid-panel-descriptor',
        message: 'Extension panel descriptor is missing host metadata.',
      );
      return null;
    }
    if (!widget.extensionHostController.isExtensionEnabled(extensionId)) {
      _recordDiagnostic(
        extensionId: extensionId,
        reason: 'extension-disabled',
        message: 'Disabled extension panel was not rendered.',
      );
      return null;
    }
    for (final ExtensionPackageManifest package
        in widget.extensionHostController.state.enabledExtensions) {
      if (package.moduNote.id != extensionId) {
        continue;
      }
      for (final ExtensionPanelContribution panel
          in package.moduNote.contributes.panels) {
        if (panel.id == widget.descriptor.id && panel.html == html) {
          return _ResolvedExtensionPanel(package: package, panel: panel);
        }
      }
    }
    _recordDiagnostic(
      extensionId: extensionId,
      reason: 'unresolved-panel',
      message: 'Extension panel descriptor could not be resolved.',
    );
    return null;
  }

  void _recordDiagnostic({
    required String extensionId,
    required String reason,
    required String message,
  }) {
    final ExtensionDiagnostic diagnostic = ExtensionDiagnostic(
      extensionId: extensionId,
      level: ExtensionDiagnosticLevel.warning,
      reason: reason,
      message: message,
    );
    final ExtensionDiagnosticSink? diagnosticSink =
        widget.bridgeContext.diagnosticSink;
    if (diagnosticSink == null) {
      widget.extensionHostController.recordDiagnostic(diagnostic);
      return;
    }
    diagnosticSink(diagnostic);
  }

  void _disposeActiveRequest() {
    final ExtensionBridge? bridge = _bridge;
    final ExtensionWidgetSession? session = _activeSession;
    _bridge = null;
    _request = null;
    _activeSession = null;
    if (bridge != null) {
      unawaited(bridge.dispose());
    }
    if (session != null) {
      unawaited(
        widget.extensionHostController.sessionRegistry.disposeSessionIfActive(
          session,
        ),
      );
      _scheduleSessionStatePublish();
    }
  }

  void _scheduleSessionStatePublish() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.extensionHostController.publishWidgetSessionState();
    });
  }

  bool _hasSamePanelDescriptor(
    WorkbenchPanelContributionDescriptor previous,
    WorkbenchPanelContributionDescriptor next,
  ) {
    return previous.id == next.id &&
        previous.title == next.title &&
        extensionIdForPanelDescriptor(previous) ==
            extensionIdForPanelDescriptor(next) &&
        htmlAssetForPanelDescriptor(previous) ==
            htmlAssetForPanelDescriptor(next);
  }
}

class _ResolvedExtensionPanel {
  const _ResolvedExtensionPanel({required this.package, required this.panel});

  final ExtensionPackageManifest package;
  final ExtensionPanelContribution panel;
}

class _ExtensionPanelUnavailable extends StatelessWidget {
  const _ExtensionPanelUnavailable({required this.descriptor});

  final WorkbenchPanelContributionDescriptor descriptor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '${descriptor.title} unavailable',
        key: Key('${descriptor.id}-unavailable'),
      ),
    );
  }
}

/// Returns whether a workbench panel descriptor belongs to an extension.
bool isExtensionPanelDescriptor(
  WorkbenchPanelContributionDescriptor descriptor,
) {
  return extensionIdForPanelDescriptor(descriptor) != null &&
      htmlAssetForPanelDescriptor(descriptor) != null;
}

/// Returns the owning extension id stored on a panel descriptor.
String? extensionIdForPanelDescriptor(
  WorkbenchPanelContributionDescriptor descriptor,
) {
  final Object? extensionId =
      descriptor.metadata[ExtensionContributionMetadataKeys.extensionId];
  return extensionId is String && extensionId.isNotEmpty ? extensionId : null;
}

/// Returns the extension HTML asset stored on a panel descriptor.
String? htmlAssetForPanelDescriptor(
  WorkbenchPanelContributionDescriptor descriptor,
) {
  final Object? html =
      descriptor.metadata[ExtensionContributionMetadataKeys.html];
  return html is String && html.isNotEmpty ? html : null;
}
