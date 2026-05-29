import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/rendering/ink_canvas.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/extensions/bridge/extension_external_handoff.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/widgets/extension_manager_panel.dart';
import 'package:modu_note/extensions/widgets/extension_panel_renderer.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_defaults.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/widgets/collaboration_panel.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/layout/fixed_workbench_layout_host.dart';
import 'package:modu_note/workbench/layout/workbench_layout_host.dart';
import 'package:modu_note/workbench/runtime/script_runtime_bloc.dart';
import 'package:modu_note/workbench/runtime/script_runtime_service.dart';
import 'package:modu_note/workbench/runtime/widgets/runtime_console_panel.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_contributions.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_state.dart';

/// Material icon used consistently for eraser tool affordances.
const IconData _eraserToolIcon = Icons.rectangle_outlined;

/// Main blank-note workspace for the ink-core MVP.
///
/// Maintainer warning: do not route canvas pointer samples, preview geometry,
/// active stroke buffers, or render-path data through `WorkspaceBloc`.
/// `InkCanvas` continues to bind directly to the active `InkEditorController`.
class BlankNoteWorkspaceScreen extends StatefulWidget {
  /// Creates the blank-note workspace screen.
  const BlankNoteWorkspaceScreen({
    super.key,
    this.title = 'ModuNote',
    this.contextLabel = 'Ink Core MVP',
    this.onBackRequested,
    this.onTitleChanged,
    this.contributionCatalog,
    this.extensionHostController,
    this.extensionWidgetHost,
    this.collaborationCoordinator,
    this.collaborationClientControls,
    this.useDocumentFirstShell = false,
  });

  /// User-visible title rendered by the workspace app bar.
  final String title;

  /// Context label rendered on the trailing edge of the app bar.
  final String contextLabel;

  /// Optional back action shown when the workspace is editor-route scoped.
  final VoidCallback? onBackRequested;

  /// Optional callback invoked after the document title metadata changes.
  final ValueChanged<String>? onTitleChanged;

  /// Optional workbench contribution catalog override for tests or hosts.
  final WorkbenchContributionCatalog? contributionCatalog;

  /// Optional extension host controller override for tests or embedders.
  final ExtensionHostController? extensionHostController;

  /// Extension widget host used for selected HTML panel contributions.
  final ExtensionWidgetHost? extensionWidgetHost;

  /// Optional route-scoped collaboration coordinator override.
  final CollaborationSessionCoordinator? collaborationCoordinator;

  /// Optional client controls rendered inside the collaboration panel.
  final CollaborationClientSessionControls? collaborationClientControls;

  /// Whether this route should use the note-taking document-first shell.
  final bool useDocumentFirstShell;

  @override
  State<BlankNoteWorkspaceScreen> createState() {
    return _BlankNoteWorkspaceScreenState();
  }
}

class _BlankNoteWorkspaceScreenState extends State<BlankNoteWorkspaceScreen> {
  late ExtensionHostController _extensionHostController;
  late bool _ownsExtensionHostController;
  CollaborationSessionCoordinator? _collaborationCoordinator;
  bool _ownsCollaborationCoordinator = false;

  @override
  void initState() {
    super.initState();
    _configureExtensionHostController();
    _configureCollaborationCoordinator();
  }

  @override
  void didUpdateWidget(BlankNoteWorkspaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.extensionHostController != widget.extensionHostController) {
      _extensionHostController.removeListener(_handleExtensionHostChanged);
      if (_ownsExtensionHostController) {
        _extensionHostController.dispose();
      }
      _configureExtensionHostController();
    }
    if (oldWidget.collaborationCoordinator != widget.collaborationCoordinator ||
        oldWidget.useDocumentFirstShell != widget.useDocumentFirstShell) {
      _disposeOwnedCollaborationCoordinator();
      _configureCollaborationCoordinator();
    }
  }

  @override
  void dispose() {
    _extensionHostController.removeListener(_handleExtensionHostChanged);
    if (_ownsExtensionHostController) {
      _extensionHostController.dispose();
    }
    _disposeOwnedCollaborationCoordinator();
    super.dispose();
  }

  /// Builds the workspace shell from bloc-managed lifecycle and shell state.
  @override
  Widget build(BuildContext context) {
    final WorkbenchContributionCatalog effectiveContributionCatalog =
        widget.contributionCatalog ??
        createWorkspaceContributionCatalog(
          extensionPackages: _extensionHostController.state.extensions,
          isExtensionEnabled: _extensionHostController.isExtensionEnabled,
        );
    return BlocConsumer<WorkspaceBloc, WorkspaceState>(
      listenWhen: (WorkspaceState previous, WorkspaceState current) {
        return current.failureSnapshot != null &&
            current.failureSnapshot?.sequence !=
                previous.failureSnapshot?.sequence;
      },
      listener: (BuildContext context, WorkspaceState state) {
        final WorkspaceFailureSnapshot? failureSnapshot = state.failureSnapshot;
        if (failureSnapshot == null) {
          return;
        }
        final String message = _failureMessage(failureSnapshot);
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (BuildContext context, WorkspaceState state) {
        if (widget.useDocumentFirstShell) {
          return Scaffold(
            backgroundColor: _DocumentShellTokens.workbench,
            body: SafeArea(
              child: _WorkspaceBody(
                state: state,
                title: widget.title,
                contextLabel: widget.contextLabel,
                onBackRequested: widget.onBackRequested,
                onTitleChanged: widget.onTitleChanged,
                contributionCatalog: effectiveContributionCatalog,
                extensionHostController: _extensionHostController,
                extensionWidgetHost: widget.extensionWidgetHost,
                collaborationCoordinator: _collaborationCoordinator,
                collaborationClientControls: widget.collaborationClientControls,
                useDocumentFirstShell: true,
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            leading: widget.onBackRequested == null
                ? null
                : IconButton(
                    key: const Key('workspace-back-button'),
                    onPressed: widget.onBackRequested,
                    icon: const Icon(Icons.arrow_back),
                  ),
            title: Text(widget.title),
            centerTitle: false,
            actions: <Widget>[
              Padding(
                padding: EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    widget.contextLabel,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: _WorkspaceBody(
              state: state,
              title: widget.title,
              contextLabel: widget.contextLabel,
              onBackRequested: widget.onBackRequested,
              onTitleChanged: widget.onTitleChanged,
              contributionCatalog: effectiveContributionCatalog,
              extensionHostController: _extensionHostController,
              extensionWidgetHost: widget.extensionWidgetHost,
              collaborationCoordinator: _collaborationCoordinator,
              collaborationClientControls: widget.collaborationClientControls,
              useDocumentFirstShell: false,
            ),
          ),
        );
      },
    );
  }

  void _configureExtensionHostController() {
    final ExtensionHostController? providedController =
        widget.extensionHostController;
    _ownsExtensionHostController = providedController == null;
    _extensionHostController =
        providedController ?? ExtensionHostController.projectLocal();
    _extensionHostController.addListener(_handleExtensionHostChanged);
    if (_ownsExtensionHostController) {
      _extensionHostController.refresh();
    }
  }

  void _configureCollaborationCoordinator() {
    final CollaborationSessionCoordinator? providedCoordinator =
        widget.collaborationCoordinator;
    if (providedCoordinator != null) {
      _collaborationCoordinator = providedCoordinator;
      _ownsCollaborationCoordinator = false;
      return;
    }
    if (!widget.useDocumentFirstShell) {
      _collaborationCoordinator = null;
      _ownsCollaborationCoordinator = false;
      return;
    }
    _collaborationCoordinator = createDefaultCollaborationCoordinator();
    _ownsCollaborationCoordinator = true;
  }

  void _disposeOwnedCollaborationCoordinator() {
    if (_ownsCollaborationCoordinator) {
      _collaborationCoordinator?.dispose();
    }
    _collaborationCoordinator = null;
    _ownsCollaborationCoordinator = false;
  }

  void _handleExtensionHostChanged() {
    if (mounted) {
      setState(() {});
    }
  }
}

class _WorkspaceBody extends StatelessWidget {
  const _WorkspaceBody({
    required this.state,
    required this.title,
    required this.contextLabel,
    required this.onBackRequested,
    required this.onTitleChanged,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.extensionWidgetHost,
    required this.collaborationCoordinator,
    required this.collaborationClientControls,
    required this.useDocumentFirstShell,
  });

  final WorkspaceState state;
  final String title;
  final String contextLabel;
  final VoidCallback? onBackRequested;
  final ValueChanged<String>? onTitleChanged;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final ExtensionWidgetHost? extensionWidgetHost;
  final CollaborationSessionCoordinator? collaborationCoordinator;
  final CollaborationClientSessionControls? collaborationClientControls;
  final bool useDocumentFirstShell;

  @override
  Widget build(BuildContext context) {
    switch (state.lifecycleStatus) {
      case WorkspaceLifecycleStatus.initial:
      case WorkspaceLifecycleStatus.initializing:
        return const _WorkspacePlaceholder(
          message: 'Preparing the workspace session...',
        );
      case WorkspaceLifecycleStatus.failure:
        return _WorkspaceFailureView(failureSnapshot: state.failureSnapshot);
      case WorkspaceLifecycleStatus.shutdown:
        return const _WorkspacePlaceholder(
          message: 'Workspace session shut down.',
        );
      case WorkspaceLifecycleStatus.ready:
        final InkEditorController? controller =
            state.activeSessionHandle?.controller;
        final InkEditorUiState? uiState = state.shellSnapshot;
        if (controller == null || uiState == null) {
          return const _WorkspacePlaceholder(
            message: 'Preparing the workspace session...',
          );
        }
        final Widget readyBody = _ReadyWorkspaceBody(
          controller: controller,
          uiState: uiState,
          title: title,
          contextLabel: contextLabel,
          onBackRequested: onBackRequested,
          onTitleChanged: onTitleChanged,
          contributionCatalog: contributionCatalog,
          extensionHostController: extensionHostController,
          extensionWidgetHost: extensionWidgetHost,
          collaborationCoordinator: collaborationCoordinator,
          collaborationClientControls: collaborationClientControls,
          useDocumentFirstShell: useDocumentFirstShell,
        );
        if (useDocumentFirstShell) {
          return readyBody;
        }
        return Padding(padding: const EdgeInsets.all(20), child: readyBody);
    }
  }
}

class _ReadyWorkspaceBody extends StatefulWidget {
  const _ReadyWorkspaceBody({
    required this.controller,
    required this.uiState,
    required this.title,
    required this.contextLabel,
    required this.onBackRequested,
    required this.onTitleChanged,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.extensionWidgetHost,
    required this.collaborationCoordinator,
    required this.collaborationClientControls,
    required this.useDocumentFirstShell,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final String title;
  final String contextLabel;
  final VoidCallback? onBackRequested;
  final ValueChanged<String>? onTitleChanged;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final ExtensionWidgetHost? extensionWidgetHost;
  final CollaborationSessionCoordinator? collaborationCoordinator;
  final CollaborationClientSessionControls? collaborationClientControls;
  final bool useDocumentFirstShell;

  @override
  State<_ReadyWorkspaceBody> createState() {
    return _ReadyWorkspaceBodyState();
  }
}

class _ReadyWorkspaceBodyState extends State<_ReadyWorkspaceBody> {
  late final ScriptRuntimeBloc _runtimeBloc;
  late EditorRegionScreenshotController _screenshotController;

  @override
  void initState() {
    super.initState();
    _runtimeBloc = ScriptRuntimeBloc(
      runtimeService: ScriptRuntimeService.localDesktop(),
    );
    _screenshotController = _createScreenshotController(widget.controller);
    widget.collaborationCoordinator?.attachEditor(widget.controller);
  }

  @override
  void didUpdateWidget(covariant _ReadyWorkspaceBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool controllerChanged = oldWidget.controller != widget.controller;
    final bool coordinatorChanged =
        oldWidget.collaborationCoordinator != widget.collaborationCoordinator;
    if (controllerChanged) {
      _screenshotController.cancelSelection();
      _screenshotController.dispose();
      _screenshotController = _createScreenshotController(widget.controller);
    }
    if (controllerChanged || coordinatorChanged) {
      oldWidget.collaborationCoordinator?.detachEditor();
      widget.collaborationCoordinator?.attachEditor(widget.controller);
    }
  }

  @override
  void dispose() {
    widget.collaborationCoordinator?.detachEditor();
    _screenshotController.dispose();
    _runtimeBloc.close();
    super.dispose();
  }

  /// Prompts for a new title and writes it into document metadata.
  Future<void> _requestTitleRename(BuildContext context) async {
    final String? requestedTitle = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _RenameNoteDialog(initialTitle: widget.title);
      },
    );
    final String nextTitle = requestedTitle?.trim() ?? '';
    if (nextTitle.isEmpty || nextTitle == widget.title) {
      return;
    }
    widget.controller.updateDocumentMetadata(
      metadataPatch: <String, String>{'title': nextTitle},
      source: 'note-title-rename',
    );
    widget.onTitleChanged?.call(nextTitle);
  }

  @override
  Widget build(BuildContext context) {
    final LibraryNoteTemplate template = libraryNoteTemplateFromMetadata(
      widget.controller.document.metadata,
    );
    final LibraryNoteCover cover = libraryNoteCoverFromMetadata(
      widget.controller.document.metadata,
    );

    final WorkbenchPanelContributionDescriptor? bottomPanel =
        selectBottomPanelContribution(widget.contributionCatalog);

    return BlocProvider<ScriptRuntimeBloc>.value(
      value: _runtimeBloc,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          if (widget.useDocumentFirstShell) {
            return _DocumentFirstWorkspaceLayout(
              controller: widget.controller,
              uiState: widget.uiState,
              title: widget.title,
              contextLabel: widget.contextLabel,
              onBackRequested: widget.onBackRequested,
              onTitleRenameRequested: widget.onTitleChanged == null
                  ? null
                  : () {
                      _requestTitleRename(context);
                    },
              template: template,
              cover: cover,
              contributionCatalog: widget.contributionCatalog,
              extensionHostController: widget.extensionHostController,
              extensionWidgetHost: widget.extensionWidgetHost,
              collaborationCoordinator: widget.collaborationCoordinator!,
              collaborationClientControls: widget.collaborationClientControls,
              screenshotController: _screenshotController,
            );
          }
          final bool useWidePaneLayout = shouldUseWideWorkbenchPaneLayout(
            constraints.maxWidth,
          );
          if (!useWidePaneLayout) {
            return _CompactWorkspaceLayout(
              controller: widget.controller,
              uiState: widget.uiState,
              template: template,
              cover: cover,
              contributionCatalog: widget.contributionCatalog,
              extensionHostController: widget.extensionHostController,
              bottomPanel: bottomPanel,
              screenshotController: _screenshotController,
            );
          }
          return _WideWorkspaceLayout(
            controller: widget.controller,
            uiState: widget.uiState,
            template: template,
            cover: cover,
            contributionCatalog: widget.contributionCatalog,
            extensionHostController: widget.extensionHostController,
            extensionWidgetHost: widget.extensionWidgetHost,
            screenshotController: _screenshotController,
          );
        },
      ),
    );
  }

  EditorRegionScreenshotController _createScreenshotController(
    InkEditorController controller,
  ) {
    return EditorRegionScreenshotController(
      metadataReader: () {
        return (
          documentId: controller.document.id,
          pageId: controller.currentPage.id,
        );
      },
    );
  }
}

/// Dialog that owns the text controller for note-title edits.
class _RenameNoteDialog extends StatefulWidget {
  /// Creates a title rename dialog initialized with the current title.
  const _RenameNoteDialog({required this.initialTitle});

  /// Title shown in the text field when the dialog opens.
  final String initialTitle;

  @override
  State<_RenameNoteDialog> createState() {
    return _RenameNoteDialogState();
  }
}

class _RenameNoteDialogState extends State<_RenameNoteDialog> {
  late final TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename note'),
      content: TextField(
        key: const Key('note-title-rename-field'),
        controller: _titleController,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(labelText: 'Note name'),
        onSubmitted: (String value) {
          Navigator.of(context).pop(value);
        },
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('note-title-rename-cancel-button'),
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('note-title-rename-save-button'),
          onPressed: () {
            Navigator.of(context).pop(_titleController.text);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Warm cream and coral colors used by the document-first note shell.
abstract final class _DocumentShellTokens {
  /// Background behind the centered note page.
  static const Color workbench = Color(0xFFFAF9F5);

  /// Floating toolbar and chrome surface color.
  static const Color toolbar = Color(0xFFFFFDFA);

  /// Muted floating surface color for metadata and panels.
  static const Color panel = Color(0xFFFFFDFA);

  /// Coral primary accent used in the floating toolbar.
  static const Color accent = Color(0xFFCC785C);

  /// Text and icon color used on coral primary controls.
  static const Color onAccent = Color(0xFFFFFFFF);

  /// Primary text/icon color on light chrome.
  static const Color onToolbar = Color(0xFF141413);

  /// Secondary text/icon color for low-priority chrome details.
  static const Color muted = Color(0xFF6C6A64);

  /// Hairline border color used by floating surfaces.
  static const Color hairline = Color(0xFFE6DFD8);

  /// Minimum width where all top chrome clusters can sit on one row.
  static const double wideChromeBreakpoint = 900;

  /// Default secondary panel width on wide document-first viewports.
  static const double defaultPanelWidth = 700;

  /// Minimum user-resized secondary panel width.
  static const double minPanelWidth = 320;

  /// Maximum user-resized secondary panel width.
  static const double maxPanelWidth = 900;
}

/// Wide workbench shell that hosts the editor and auxiliary panel panes.
class _WideWorkspaceLayout extends StatefulWidget {
  const _WideWorkspaceLayout({
    required this.controller,
    required this.uiState,
    required this.template,
    required this.cover,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.extensionWidgetHost,
    required this.screenshotController,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final ExtensionWidgetHost? extensionWidgetHost;
  final EditorRegionScreenshotController screenshotController;

  @override
  State<_WideWorkspaceLayout> createState() {
    return _WideWorkspaceLayoutState();
  }
}

class _WideWorkspaceLayoutState extends State<_WideWorkspaceLayout> {
  String? _selectedAuxiliaryPanelId;

  @override
  void didUpdateWidget(covariant _WideWorkspaceLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedAuxiliaryPanelId == null) {
      return;
    }
    if (_panelById(widget.contributionCatalog, _selectedAuxiliaryPanelId!) ==
        null) {
      _selectedAuxiliaryPanelId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final WorkbenchPanelContributionDescriptor? selectedAuxiliaryPanel =
        _selectedAuxiliaryPanel();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: FixedWorkbenchLayoutHost(
            controlsPanel: _WorkspaceControlsSidebar(
              controller: widget.controller,
              uiState: widget.uiState,
              template: widget.template,
              cover: widget.cover,
              contributionCatalog: widget.contributionCatalog,
              extensionHostController: widget.extensionHostController,
            ),
            editorRegion: _EditorCanvasSurface(
              controller: widget.controller,
              template: widget.template,
              screenshotController: widget.screenshotController,
            ),
            auxiliaryPanel: _buildOptionalFixedPanel(
              context,
              selectedAuxiliaryPanel,
              onReturnToInspector:
                  selectedAuxiliaryPanel != null &&
                      isExtensionPanelDescriptor(selectedAuxiliaryPanel)
                  ? _returnToInspector
                  : null,
            ),
            bottomPanel: _buildOptionalFixedPanel(
              context,
              selectBottomPanelContribution(widget.contributionCatalog),
            ),
          ),
        ),
      ],
    );
  }

  Widget? _buildOptionalFixedPanel(
    BuildContext context,
    WorkbenchPanelContributionDescriptor? descriptor, {
    VoidCallback? onReturnToInspector,
  }) {
    if (descriptor == null) {
      return null;
    }
    return _buildFixedPanel(
      context,
      descriptor,
      onReturnToInspector: onReturnToInspector,
    );
  }

  Widget _buildFixedPanel(
    BuildContext context,
    WorkbenchPanelContributionDescriptor descriptor, {
    VoidCallback? onReturnToInspector,
  }) {
    if (isExtensionPanelDescriptor(descriptor)) {
      final Widget extensionPanel = _buildExtensionPanel(context, descriptor);
      if (onReturnToInspector == null) {
        return extensionPanel;
      }
      return _SelectedExtensionPanel(
        descriptor: descriptor,
        commandActions: _extensionCommandActionsForPanel(
          widget.contributionCatalog,
          descriptor,
          widget.extensionHostController,
        ),
        onReturnToInspector: onReturnToInspector,
        onCommandSelected: (WorkbenchCommandContributionDescriptor command) {
          _routeContributionCommand(
            context: context,
            contributionCatalog: widget.contributionCatalog,
            extensionHostController: widget.extensionHostController,
            commandId: command.commandId,
          );
        },
        child: extensionPanel,
      );
    }
    if (descriptor.id == WorkspaceContributionIds.runtimeConsolePanel) {
      return RuntimeConsolePanel(key: Key('${descriptor.id}-widget'));
    }
    if (descriptor.id == WorkspaceContributionIds.inspectorPanel) {
      return _InspectorPlaceholderPanel(
        descriptor: descriptor,
        uiState: widget.uiState,
        extensionHostController: widget.extensionHostController,
        extensionPanelDescriptors: _extensionPanelDescriptors(
          widget.contributionCatalog,
        ),
        onExtensionPanelSelected: _selectExtensionPanel,
      );
    }
    return _UnsupportedWorkbenchPanel(descriptor: descriptor);
  }

  Widget _buildExtensionPanel(
    BuildContext context,
    WorkbenchPanelContributionDescriptor descriptor,
  ) {
    const WorkspaceContributionCommandRouter commandRouter =
        WorkspaceContributionCommandRouter();
    return ExtensionPanelRenderer(
      key: Key('${descriptor.id}-extension-widget'),
      descriptor: descriptor,
      extensionHostController: widget.extensionHostController,
      widgetHost: widget.extensionWidgetHost,
      bridgeContext: ExtensionPanelBridgeContext.forController(
        controller: widget.controller,
        regionScreenshotRequester: (EditorRegionScreenshotRequest request) {
          return widget.screenshotController.requestRegionScreenshot(request);
        },
        imageClipboardWriter: writeScreenshotImageToClipboard,
        externalUrlOpener: openExternalUrl,
        commandExecutor:
            (String commandId, Map<String, Object?> arguments) async {
              final WorkspaceEvent? event = commandRouter.eventForCommandId(
                commandId,
              );
              if (event == null) {
                return <String, Object?>{
                  'accepted': false,
                  'reason': 'unsupported-host-command',
                };
              }
              context.read<WorkspaceBloc>().add(event);
              return <String, Object?>{
                'accepted': true,
                'commandId': commandId,
              };
            },
        diagnosticSink: widget.extensionHostController.recordDiagnostic,
      ),
    );
  }

  WorkbenchPanelContributionDescriptor? _selectedAuxiliaryPanel() {
    final String? selectedPanelId = _selectedAuxiliaryPanelId;
    if (selectedPanelId != null) {
      final WorkbenchPanelContributionDescriptor? selectedPanel = _panelById(
        widget.contributionCatalog,
        selectedPanelId,
      );
      if (selectedPanel != null) {
        return selectedPanel;
      }
    }
    return selectPreferredAuxiliaryPanelContribution(
      widget.contributionCatalog,
    );
  }

  void _selectExtensionPanel(WorkbenchPanelContributionDescriptor descriptor) {
    setState(() {
      _selectedAuxiliaryPanelId = descriptor.id;
    });
  }

  void _returnToInspector() {
    setState(() {
      _selectedAuxiliaryPanelId = null;
    });
  }
}

/// Document-first editor shell used by library-opened notes.
class _DocumentFirstWorkspaceLayout extends StatefulWidget {
  /// Creates a centered note workspace with floating controls.
  const _DocumentFirstWorkspaceLayout({
    required this.controller,
    required this.uiState,
    required this.title,
    required this.contextLabel,
    required this.onBackRequested,
    required this.onTitleRenameRequested,
    required this.template,
    required this.cover,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.extensionWidgetHost,
    required this.collaborationCoordinator,
    required this.collaborationClientControls,
    required this.screenshotController,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final String title;
  final String contextLabel;
  final VoidCallback? onBackRequested;
  final VoidCallback? onTitleRenameRequested;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final ExtensionWidgetHost? extensionWidgetHost;
  final CollaborationSessionCoordinator collaborationCoordinator;
  final CollaborationClientSessionControls? collaborationClientControls;
  final EditorRegionScreenshotController screenshotController;

  @override
  State<_DocumentFirstWorkspaceLayout> createState() {
    return _DocumentFirstWorkspaceLayoutState();
  }
}

class _DocumentFirstWorkspaceLayoutState
    extends State<_DocumentFirstWorkspaceLayout> {
  String? _visiblePanelId;
  bool _showToolOptions = false;
  double? _preferredPanelWidth;

  @override
  void didUpdateWidget(covariant _DocumentFirstWorkspaceLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? visiblePanelId = _visiblePanelId;
    if (visiblePanelId == null) {
      return;
    }
    if (_panelById(widget.contributionCatalog, visiblePanelId) == null) {
      _visiblePanelId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final WorkbenchPanelContributionDescriptor? visiblePanel = _visiblePanel();
    final WorkbenchPanelContributionDescriptor? inspectorPanel = _panelById(
      widget.contributionCatalog,
      WorkspaceContributionIds.inspectorPanel,
    );
    final WorkbenchPanelContributionDescriptor? runtimePanel =
        selectBottomPanelContribution(widget.contributionCatalog);
    final WorkbenchPanelContributionDescriptor? collaborationPanel = _panelById(
      widget.contributionCatalog,
      WorkspaceContributionIds.collaborationPanel,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isCompact =
            constraints.maxWidth < _DocumentShellTokens.wideChromeBreakpoint;
        final double chromeHeight = isCompact ? 148 : 88;
        final double panelWidth = _panelWidthForConstraints(
          constraints,
          isCompact: isCompact,
        );
        return DecoratedBox(
          key: const Key('document-first-workspace-shell'),
          decoration: const BoxDecoration(
            color: _DocumentShellTokens.workbench,
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                top: chromeHeight,
                child: _DocumentPageStage(
                  controller: widget.controller,
                  template: widget.template,
                  screenshotController: widget.screenshotController,
                  isCompact: isCompact,
                  collaborationCoordinator: widget.collaborationCoordinator,
                ),
              ),
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: _DocumentTopChrome(
                  title: widget.title,
                  contextLabel: widget.contextLabel,
                  onBackRequested: widget.onBackRequested,
                  onTitleRenameRequested: widget.onTitleRenameRequested,
                  controller: widget.controller,
                  uiState: widget.uiState,
                  contributionCatalog: widget.contributionCatalog,
                  extensionHostController: widget.extensionHostController,
                  inspectorPanel: inspectorPanel,
                  runtimePanel: runtimePanel,
                  collaborationPanel: collaborationPanel,
                  collaborationCoordinator: widget.collaborationCoordinator,
                  visiblePanelId: _visiblePanelId,
                  isCompact: isCompact,
                  showToolOptions: _showToolOptions,
                  onToolOptionsToggle: _toggleToolOptions,
                  onPanelToggle: _togglePanel,
                ),
              ),
              if (_showToolOptions)
                Positioned(
                  top: isCompact ? 142 : 76,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: _DocumentToolOptionsSurface(
                      controller: widget.controller,
                      uiState: widget.uiState,
                    ),
                  ),
                ),
              Positioned(
                left: 20,
                right: isCompact ? 20 : 110,
                bottom: 18,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _DocumentStatusDock(
                    uiState: widget.uiState,
                    template: widget.template,
                    cover: widget.cover,
                  ),
                ),
              ),
              Positioned(
                right: 20,
                bottom: isCompact ? 74 : 18,
                child: _PageCounterBadge(
                  pageIndex: widget.controller.document.pages.indexWhere((
                    InkPage page,
                  ) {
                    return page.id == widget.controller.currentPage.id;
                  }),
                  pageCount: widget.controller.document.pages.length,
                ),
              ),
              if (visiblePanel != null)
                Positioned(
                  top: chromeHeight,
                  right: isCompact ? 12 : 20,
                  bottom: 18,
                  width: panelWidth,
                  child: _DocumentPanelSheet(
                    descriptor: visiblePanel,
                    onClose: _hidePanel,
                    isResizable: !isCompact,
                    onResizeUpdate: (DragUpdateDetails details) {
                      _resizePanel(
                        details,
                        constraints: constraints,
                        isCompact: isCompact,
                      );
                    },
                    child: _buildPanelContent(
                      context,
                      visiblePanel,
                      onReturnToInspector:
                          isExtensionPanelDescriptor(visiblePanel)
                          ? _returnToInspector
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Returns the active overlay panel width for the current viewport.
  double _panelWidthForConstraints(
    BoxConstraints constraints, {
    required bool isCompact,
  }) {
    if (isCompact) {
      return math.max(0.0, constraints.maxWidth - 24);
    }
    final double maximumWidth = _maximumResizablePanelWidth(
      constraints.maxWidth,
    );
    final double preferredWidth =
        _preferredPanelWidth ?? _DocumentShellTokens.defaultPanelWidth;
    return preferredWidth
        .clamp(_DocumentShellTokens.minPanelWidth, maximumWidth)
        .toDouble();
  }

  /// Applies a horizontal drag delta to the session-local panel width.
  void _resizePanel(
    DragUpdateDetails details, {
    required BoxConstraints constraints,
    required bool isCompact,
  }) {
    if (isCompact) {
      return;
    }
    final double currentWidth = _panelWidthForConstraints(
      constraints,
      isCompact: isCompact,
    );
    final double nextWidth = currentWidth - details.delta.dx;
    setState(() {
      _preferredPanelWidth = nextWidth
          .clamp(
            _DocumentShellTokens.minPanelWidth,
            _maximumResizablePanelWidth(constraints.maxWidth),
          )
          .toDouble();
    });
  }

  /// Computes the largest allowed panel width for a wide viewport.
  double _maximumResizablePanelWidth(double viewportWidth) {
    return math.min(
      _DocumentShellTokens.maxPanelWidth,
      math.max(_DocumentShellTokens.minPanelWidth, viewportWidth - 80),
    );
  }

  Widget _buildPanelContent(
    BuildContext context,
    WorkbenchPanelContributionDescriptor descriptor, {
    VoidCallback? onReturnToInspector,
  }) {
    if (isExtensionPanelDescriptor(descriptor)) {
      final Widget extensionPanel = _buildExtensionPanel(context, descriptor);
      if (onReturnToInspector == null) {
        return extensionPanel;
      }
      return _SelectedExtensionPanel(
        descriptor: descriptor,
        commandActions: _extensionCommandActionsForPanel(
          widget.contributionCatalog,
          descriptor,
          widget.extensionHostController,
        ),
        onReturnToInspector: onReturnToInspector,
        onCommandSelected: (WorkbenchCommandContributionDescriptor command) {
          _routeContributionCommand(
            context: context,
            contributionCatalog: widget.contributionCatalog,
            extensionHostController: widget.extensionHostController,
            commandId: command.commandId,
          );
        },
        child: extensionPanel,
      );
    }
    if (descriptor.id == WorkspaceContributionIds.runtimeConsolePanel) {
      return RuntimeConsolePanel(key: Key('${descriptor.id}-widget'));
    }
    if (descriptor.id == WorkspaceContributionIds.collaborationPanel) {
      return CollaborationPanel(
        coordinator: widget.collaborationCoordinator,
        clientControls: widget.collaborationClientControls,
      );
    }
    if (descriptor.id == WorkspaceContributionIds.inspectorPanel) {
      return _InspectorPlaceholderPanel(
        descriptor: descriptor,
        uiState: widget.uiState,
        extensionHostController: widget.extensionHostController,
        extensionPanelDescriptors: _extensionPanelDescriptors(
          widget.contributionCatalog,
        ),
        onExtensionPanelSelected: _selectExtensionPanel,
      );
    }
    return _UnsupportedWorkbenchPanel(descriptor: descriptor);
  }

  Widget _buildExtensionPanel(
    BuildContext context,
    WorkbenchPanelContributionDescriptor descriptor,
  ) {
    const WorkspaceContributionCommandRouter commandRouter =
        WorkspaceContributionCommandRouter();
    return ExtensionPanelRenderer(
      key: Key('${descriptor.id}-extension-widget'),
      descriptor: descriptor,
      extensionHostController: widget.extensionHostController,
      widgetHost: widget.extensionWidgetHost,
      bridgeContext: ExtensionPanelBridgeContext.forController(
        controller: widget.controller,
        regionScreenshotRequester: (EditorRegionScreenshotRequest request) {
          return widget.screenshotController.requestRegionScreenshot(request);
        },
        imageClipboardWriter: writeScreenshotImageToClipboard,
        externalUrlOpener: openExternalUrl,
        commandExecutor:
            (String commandId, Map<String, Object?> arguments) async {
              final WorkspaceEvent? event = commandRouter.eventForCommandId(
                commandId,
              );
              if (event == null) {
                return <String, Object?>{
                  'accepted': false,
                  'reason': 'unsupported-host-command',
                };
              }
              context.read<WorkspaceBloc>().add(event);
              return <String, Object?>{
                'accepted': true,
                'commandId': commandId,
              };
            },
        diagnosticSink: widget.extensionHostController.recordDiagnostic,
      ),
    );
  }

  WorkbenchPanelContributionDescriptor? _visiblePanel() {
    final String? visiblePanelId = _visiblePanelId;
    if (visiblePanelId == null) {
      return null;
    }
    return _panelById(widget.contributionCatalog, visiblePanelId);
  }

  void _togglePanel(String panelId) {
    setState(() {
      _visiblePanelId = _visiblePanelId == panelId ? null : panelId;
    });
  }

  void _hidePanel() {
    setState(() {
      _visiblePanelId = null;
    });
  }

  void _toggleToolOptions() {
    setState(() {
      _showToolOptions = !_showToolOptions;
    });
  }

  void _selectExtensionPanel(WorkbenchPanelContributionDescriptor descriptor) {
    setState(() {
      _visiblePanelId = descriptor.id;
    });
  }

  void _returnToInspector() {
    setState(() {
      _visiblePanelId = WorkspaceContributionIds.inspectorPanel;
    });
  }
}

WorkbenchPanelContributionDescriptor? _panelById(
  WorkbenchContributionCatalog catalog,
  String panelId,
) {
  for (final WorkbenchContributionDescriptor descriptor
      in catalog.descriptorsOfKind(WorkbenchContributionKind.panel)) {
    if (descriptor case final WorkbenchPanelContributionDescriptor panel
        when panel.id == panelId) {
      return panel;
    }
  }
  return null;
}

List<WorkbenchPanelContributionDescriptor> _extensionPanelDescriptors(
  WorkbenchContributionCatalog catalog,
) {
  return <WorkbenchPanelContributionDescriptor>[
    for (final WorkbenchContributionDescriptor descriptor
        in catalog.descriptorsOfKind(WorkbenchContributionKind.panel))
      if (descriptor case final WorkbenchPanelContributionDescriptor panel)
        if (isExtensionPanelDescriptor(panel) &&
            panel.placementHints.contains(
              WorkbenchContributionPlacementHint.rightPanel,
            ))
          panel,
  ];
}

/// Returns extension command actions owned by the selected panel extension.
List<_ExtensionPanelCommandAction> _extensionCommandActionsForPanel(
  WorkbenchContributionCatalog catalog,
  WorkbenchPanelContributionDescriptor panel,
  ExtensionHostController extensionHostController,
) {
  final String? extensionId = extensionIdForPanelDescriptor(panel);
  if (extensionId == null) {
    return const <_ExtensionPanelCommandAction>[];
  }
  final bool isCommandHandlerReady = _isCommandHandlerReadyForPanel(
    extensionHostController,
    panel,
  );
  return <_ExtensionPanelCommandAction>[
    for (final WorkbenchContributionDescriptor descriptor
        in catalog.descriptorsOfKind(WorkbenchContributionKind.command))
      if (descriptor case final WorkbenchCommandContributionDescriptor command)
        if (_extensionIdForCommandDescriptor(command) == extensionId)
          _ExtensionPanelCommandAction(
            descriptor: command,
            isEnabled:
                _commandHandlerForCommandDescriptor(command) != 'widget' ||
                isCommandHandlerReady,
          ),
  ];
}

/// Returns whether the selected panel has a registered widget command handler.
bool _isCommandHandlerReadyForPanel(
  ExtensionHostController extensionHostController,
  WorkbenchPanelContributionDescriptor panel,
) {
  final String? extensionId = extensionIdForPanelDescriptor(panel);
  if (extensionId == null) {
    return false;
  }
  for (final ExtensionWidgetSessionSummary summary
      in extensionHostController.state.sessionSummaries) {
    if (summary.extensionId == extensionId &&
        summary.panelId == panel.id &&
        summary.isCommandHandlerReady) {
      return true;
    }
  }
  return false;
}

/// Returns the owning extension id stored on a command descriptor.
String? _extensionIdForCommandDescriptor(
  WorkbenchCommandContributionDescriptor descriptor,
) {
  final Object? extensionId =
      descriptor.metadata[ExtensionContributionMetadataKeys.extensionId];
  return extensionId is String && extensionId.isNotEmpty ? extensionId : null;
}

/// Returns the command handler metadata stored on a command descriptor.
String? _commandHandlerForCommandDescriptor(
  WorkbenchCommandContributionDescriptor descriptor,
) {
  final Object? commandHandler =
      descriptor.metadata[ExtensionContributionMetadataKeys.commandHandler];
  return commandHandler is String && commandHandler.isNotEmpty
      ? commandHandler
      : null;
}

/// Workbench action state for an extension command button.
class _ExtensionPanelCommandAction {
  /// Creates command button state for one extension command descriptor.
  const _ExtensionPanelCommandAction({
    required this.descriptor,
    required this.isEnabled,
  });

  /// Command descriptor invoked by this action.
  final WorkbenchCommandContributionDescriptor descriptor;

  /// Whether the command can currently be invoked from the panel chrome.
  final bool isEnabled;
}

/// Centered document page stage for the note-taking shell.
class _DocumentPageStage extends StatelessWidget {
  /// Creates the stage that keeps the page dominant on every viewport.
  const _DocumentPageStage({
    required this.controller,
    required this.template,
    required this.screenshotController,
    required this.isCompact,
    required this.collaborationCoordinator,
  });

  final InkEditorController controller;
  final LibraryNoteTemplate template;
  final EditorRegionScreenshotController screenshotController;
  final bool isCompact;
  final CollaborationSessionCoordinator collaborationCoordinator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 8 : 12,
        8,
        isCompact ? 8 : 12,
        isCompact ? 16 : 14,
      ),
      child: _EditorCanvasSurface(
        controller: controller,
        template: template,
        screenshotController: screenshotController,
        documentFirst: true,
        collaborationCoordinator: collaborationCoordinator,
      ),
    );
  }
}

/// Floating top chrome for library-opened notes.
class _DocumentTopChrome extends StatelessWidget {
  /// Creates title, navigation, primary tools, and secondary panel actions.
  const _DocumentTopChrome({
    required this.title,
    required this.contextLabel,
    required this.onBackRequested,
    required this.onTitleRenameRequested,
    required this.controller,
    required this.uiState,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.inspectorPanel,
    required this.runtimePanel,
    required this.collaborationPanel,
    required this.collaborationCoordinator,
    required this.visiblePanelId,
    required this.isCompact,
    required this.showToolOptions,
    required this.onToolOptionsToggle,
    required this.onPanelToggle,
  });

  final String title;
  final String contextLabel;
  final VoidCallback? onBackRequested;
  final VoidCallback? onTitleRenameRequested;
  final InkEditorController controller;
  final InkEditorUiState uiState;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final WorkbenchPanelContributionDescriptor? inspectorPanel;
  final WorkbenchPanelContributionDescriptor? runtimePanel;
  final WorkbenchPanelContributionDescriptor? collaborationPanel;
  final CollaborationSessionCoordinator collaborationCoordinator;
  final String? visiblePanelId;
  final bool isCompact;
  final bool showToolOptions;
  final VoidCallback onToolOptionsToggle;
  final ValueChanged<String> onPanelToggle;

  @override
  Widget build(BuildContext context) {
    final Widget leading = _DocumentLeadingCluster(
      title: title,
      contextLabel: contextLabel,
      onBackRequested: onBackRequested,
      onTitleRenameRequested: onTitleRenameRequested,
    );
    final Widget toolbar = _FloatingWorkspaceToolbar(
      controller: controller,
      uiState: uiState,
      contributionCatalog: contributionCatalog,
      extensionHostController: extensionHostController,
      showToolOptions: showToolOptions,
      onToolOptionsToggle: onToolOptionsToggle,
    );
    final Widget panels = _DocumentPanelActions(
      inspectorPanel: inspectorPanel,
      runtimePanel: runtimePanel,
      collaborationPanel: collaborationPanel,
      collaborationCoordinator: collaborationCoordinator,
      visiblePanelId: visiblePanelId,
      onPanelToggle: onPanelToggle,
    );
    if (isCompact) {
      return Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: leading),
              const SizedBox(width: 12),
              panels,
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: toolbar,
            ),
          ),
        ],
      );
    }
    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: leading,
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: toolbar,
            ),
          ),
          Align(alignment: Alignment.centerRight, child: panels),
        ],
      ),
    );
  }
}

/// Left-side document navigation and title cluster.
class _DocumentLeadingCluster extends StatelessWidget {
  /// Creates the navigation cluster.
  const _DocumentLeadingCluster({
    required this.title,
    required this.contextLabel,
    required this.onBackRequested,
    required this.onTitleRenameRequested,
  });

  final String title;
  final String contextLabel;
  final VoidCallback? onBackRequested;
  final VoidCallback? onTitleRenameRequested;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _DocumentChromeButton(
          key: const Key('workspace-back-button'),
          tooltip: 'Back to library',
          icon: Icons.arrow_back,
          onPressed: onBackRequested,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _DocumentShellTokens.onToolbar,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      contextLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: _DocumentShellTokens.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTitleRenameRequested != null) ...<Widget>[
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('document-title-rename-button'),
                  tooltip: 'Rename note',
                  onPressed: onTitleRenameRequested,
                  icon: const Icon(Icons.edit_outlined),
                  iconSize: 18,
                  constraints: const BoxConstraints.tightFor(
                    width: 42,
                    height: 42,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Primary floating toolbar for editor tools and history.
class _FloatingWorkspaceToolbar extends StatelessWidget {
  /// Creates the compact toolbar backed by workspace events.
  const _FloatingWorkspaceToolbar({
    required this.controller,
    required this.uiState,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.showToolOptions,
    required this.onToolOptionsToggle,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final bool showToolOptions;
  final VoidCallback onToolOptionsToggle;

  @override
  Widget build(BuildContext context) {
    final WorkbenchCommandContributionDescriptor undoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.undo,
        );
    final WorkbenchCommandContributionDescriptor redoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.redo,
        );
    return Material(
      color: _DocumentShellTokens.toolbar,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: _DocumentShellTokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _FloatingToolButton(
              key: const Key('pen-tool-button'),
              tooltip: 'Pen',
              icon: Icons.edit_outlined,
              selected: uiState.selectedTool == InkTool.pen,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.pen),
                );
              },
            ),
            _FloatingToolButton(
              key: const Key('highlighter-tool-button'),
              tooltip: 'Highlighter',
              icon: Icons.border_color_outlined,
              selected: uiState.selectedTool == InkTool.highlighter,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.highlighter),
                );
              },
            ),
            _FloatingToolButton(
              key: const Key('eraser-tool-button'),
              tooltip: 'Eraser',
              icon: _eraserToolIcon,
              selected: uiState.selectedTool == InkTool.eraser,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.eraser),
                );
              },
            ),
            _FloatingToolButton(
              key: const Key('selection-tool-button'),
              tooltip: 'Selection',
              icon: Icons.select_all,
              selected: uiState.selectedTool == InkTool.selection,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.selection),
                );
              },
            ),
            _FloatingToolButton(
              key: const Key('document-tool-options-button'),
              tooltip: 'Tool options',
              icon: Icons.tune,
              selected: showToolOptions,
              onPressed: onToolOptionsToggle,
            ),
            const SizedBox(width: 6),
            _ToolbarDivider(),
            const SizedBox(width: 6),
            _FloatingToolButton(
              key: const Key('undo-button'),
              tooltip: undoContribution.title,
              icon: Icons.undo,
              selected: false,
              enabled: uiState.canUndo,
              onPressed: () {
                _routeContributionCommand(
                  context: context,
                  contributionCatalog: contributionCatalog,
                  extensionHostController: extensionHostController,
                  commandId: undoContribution.commandId,
                );
              },
            ),
            _FloatingToolButton(
              key: const Key('redo-button'),
              tooltip: redoContribution.title,
              icon: Icons.redo,
              selected: false,
              enabled: uiState.canRedo,
              onPressed: () {
                _routeContributionCommand(
                  context: context,
                  contributionCatalog: contributionCatalog,
                  extensionHostController: extensionHostController,
                  commandId: redoContribution.commandId,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Thin separator used inside the floating toolbar.
class _ToolbarDivider extends StatelessWidget {
  /// Creates a toolbar separator.
  const _ToolbarDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: VerticalDivider(
        color: _DocumentShellTokens.hairline,
        width: 1,
        thickness: 1,
      ),
    );
  }
}

/// Popover surface for contextual brush, eraser, and selection controls.
class _DocumentToolOptionsSurface extends StatelessWidget {
  /// Creates the contextual tool options surface.
  const _DocumentToolOptionsSurface({
    required this.controller,
    required this.uiState,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (uiState.selectedTool == InkTool.pen ||
        uiState.selectedTool == InkTool.highlighter) {
      child = _BrushWorkbench(controller: controller, uiState: uiState);
    } else if (uiState.selectedTool == InkTool.eraser) {
      child = const _EraserWorkbench();
    } else {
      child = _SelectionWorkbench(controller: controller, uiState: uiState);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Material(
        color: _DocumentShellTokens.panel,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _DocumentShellTokens.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: child,
        ),
      ),
    );
  }
}

/// Icon-only tool button with tooltip, focus, and selected semantics.
class _FloatingToolButton extends StatelessWidget {
  /// Creates one toolbar control.
  const _FloatingToolButton({
    required super.key,
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.onPressed,
    this.enabled = true,
  });

  final String tooltip;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color foreground = selected
        ? _DocumentShellTokens.onAccent
        : _DocumentShellTokens.onToolbar;
    final Color background = selected
        ? _DocumentShellTokens.accent
        : Colors.transparent;
    return Semantics(
      label: tooltip,
      button: true,
      selected: selected,
      enabled: enabled,
      child: Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: 42,
          child: IconButton(
            onPressed: enabled ? onPressed : null,
            style: IconButton.styleFrom(
              backgroundColor: background,
              disabledForegroundColor: _DocumentShellTokens.onToolbar
                  .withValues(alpha: 0.32),
              foregroundColor: foreground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: Icon(icon, size: 20),
          ),
        ),
      ),
    );
  }
}

/// Right-side secondary panel affordances for the document shell.
class _DocumentPanelActions extends StatelessWidget {
  /// Creates inspector and runtime panel toggles.
  const _DocumentPanelActions({
    required this.inspectorPanel,
    required this.runtimePanel,
    required this.collaborationPanel,
    required this.collaborationCoordinator,
    required this.visiblePanelId,
    required this.onPanelToggle,
  });

  final WorkbenchPanelContributionDescriptor? inspectorPanel;
  final WorkbenchPanelContributionDescriptor? runtimePanel;
  final WorkbenchPanelContributionDescriptor? collaborationPanel;
  final CollaborationSessionCoordinator collaborationCoordinator;
  final String? visiblePanelId;
  final ValueChanged<String> onPanelToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _DocumentShellTokens.toolbar,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _DocumentShellTokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _DocumentChromeButton(
              key: const Key('document-inspector-panel-button'),
              tooltip: 'Inspector',
              icon: Icons.tune,
              isActive: visiblePanelId == inspectorPanel?.id,
              onPressed: inspectorPanel == null
                  ? null
                  : () {
                      onPanelToggle(inspectorPanel!.id);
                    },
            ),
            _DocumentChromeButton(
              key: const Key('document-runtime-panel-button'),
              tooltip: 'Runtime',
              icon: Icons.terminal,
              isActive: visiblePanelId == runtimePanel?.id,
              onPressed: runtimePanel == null
                  ? null
                  : () {
                      onPanelToggle(runtimePanel!.id);
                    },
            ),
            AnimatedBuilder(
              animation: collaborationCoordinator,
              builder: (BuildContext context, Widget? child) {
                final int unreadCount = visiblePanelId == collaborationPanel?.id
                    ? 0
                    : collaborationCoordinator.chatStore.unreadCount;
                return _DocumentChromeButton(
                  key: const Key('document-collaboration-panel-button'),
                  tooltip: 'Collaboration',
                  icon: Icons.group_outlined,
                  isActive: visiblePanelId == collaborationPanel?.id,
                  badgeCount: unreadCount,
                  onPressed: collaborationPanel == null
                      ? null
                      : () {
                          onPanelToggle(collaborationPanel!.id);
                        },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon button style shared by note chrome actions.
class _DocumentChromeButton extends StatelessWidget {
  /// Creates one dark chrome action.
  const _DocumentChromeButton({
    required super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.isActive = false,
    this.badgeCount = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isActive;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox.square(
        dimension: 42,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            IconButton(
              onPressed: onPressed,
              style: IconButton.styleFrom(
                backgroundColor: isActive
                    ? _DocumentShellTokens.accent
                    : Colors.transparent,
                foregroundColor: isActive
                    ? _DocumentShellTokens.onAccent
                    : _DocumentShellTokens.onToolbar,
                disabledForegroundColor: _DocumentShellTokens.onToolbar
                    .withValues(alpha: 0.32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(icon, size: 20),
            ),
            if (badgeCount > 0)
              Positioned(
                right: 2,
                top: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _DocumentShellTokens.accent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _DocumentShellTokens.toolbar),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    child: Text(
                      badgeCount > 9 ? '9+' : badgeCount.toString(),
                      key: const Key('document-collaboration-unread-badge'),
                      style: const TextStyle(
                        color: _DocumentShellTokens.onAccent,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact visible metadata dock that keeps legacy status contracts alive.
class _DocumentStatusDock extends StatelessWidget {
  /// Creates the floating status metadata dock.
  const _DocumentStatusDock({
    required this.uiState,
    required this.template,
    required this.cover,
  });

  final InkEditorUiState uiState;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _DocumentShellTokens.toolbar,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: _DocumentShellTokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _StatusPill(label: 'Status', value: uiState.statusLabel),
              const SizedBox(width: 8),
              _StatusPill(
                label: 'Strokes',
                value: uiState.committedStrokeCount.toString(),
              ),
              const SizedBox(width: 8),
              _StatusPill(label: 'Tool', value: uiState.selectedTool.label),
              const SizedBox(width: 8),
              _StatusPill(
                key: const Key('workspace-template-pill'),
                label: 'Template',
                value: template.label,
              ),
              const SizedBox(width: 8),
              _StatusPill(
                key: const Key('workspace-cover-pill'),
                label: 'Cover',
                value: cover.label,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Current page indicator shown outside the writing surface.
class _PageCounterBadge extends StatelessWidget {
  /// Creates a stable page count indicator.
  const _PageCounterBadge({required this.pageIndex, required this.pageCount});

  final int pageIndex;
  final int pageCount;

  @override
  Widget build(BuildContext context) {
    final int visibleIndex = pageIndex < 0 ? 1 : pageIndex + 1;
    final int visibleCount = math.max(pageCount, 1);
    return Material(
      color: _DocumentShellTokens.toolbar,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _DocumentShellTokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          '$visibleIndex/$visibleCount',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: _DocumentShellTokens.onToolbar,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Floating secondary panel sheet for inspector, runtime, and extensions.
class _DocumentPanelSheet extends StatelessWidget {
  /// Creates a dismissible overlay panel.
  const _DocumentPanelSheet({
    required this.descriptor,
    required this.child,
    required this.onClose,
    required this.isResizable,
    required this.onResizeUpdate,
  });

  final WorkbenchPanelContributionDescriptor descriptor;
  final Widget child;
  final VoidCallback onClose;
  final bool isResizable;
  final GestureDragUpdateCallback onResizeUpdate;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Material(
          key: const Key('document-panel-sheet'),
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _DocumentShellTokens.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          color: _DocumentShellTokens.panel,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        descriptor.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('document-panel-close-button'),
                      tooltip: 'Close panel',
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Padding(padding: const EdgeInsets.all(10), child: child),
              ),
            ],
          ),
        ),
        if (isResizable)
          Positioned(
            left: -6,
            top: 16,
            bottom: 16,
            child: _DocumentPanelResizeHandle(onDragUpdate: onResizeUpdate),
          ),
      ],
    );
  }
}

/// Drag handle used to resize document-first secondary panels.
class _DocumentPanelResizeHandle extends StatelessWidget {
  /// Creates a panel resize handle.
  const _DocumentPanelResizeHandle({required this.onDragUpdate});

  /// Receives horizontal drag updates from the resize handle.
  final GestureDragUpdateCallback onDragUpdate;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        key: const Key('document-panel-resize-handle'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: onDragUpdate,
        child: SizedBox(
          width: 12,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _DocumentShellTokens.hairline,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const SizedBox(width: 4, height: 44),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact workbench shell that preserves the existing editor-first layout.
class _CompactWorkspaceLayout extends StatelessWidget {
  const _CompactWorkspaceLayout({
    required this.controller,
    required this.uiState,
    required this.template,
    required this.cover,
    required this.contributionCatalog,
    required this.extensionHostController,
    required this.bottomPanel,
    required this.screenshotController,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;
  final WorkbenchPanelContributionDescriptor? bottomPanel;
  final EditorRegionScreenshotController screenshotController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _WorkspaceToolbar(
          controller: controller,
          uiState: uiState,
          template: template,
          cover: cover,
          contributionCatalog: contributionCatalog,
          extensionHostController: extensionHostController,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _EditorCanvasSurface(
            controller: controller,
            template: template,
            screenshotController: screenshotController,
          ),
        ),
        if (bottomPanel != null) ...<Widget>[
          const SizedBox(height: 12),
          SizedBox(
            height: 230,
            child: RuntimeConsolePanel(key: Key('${bottomPanel!.id}-widget')),
          ),
        ],
      ],
    );
  }
}

/// Controller-bound editor canvas surface used by both layout modes.
class _EditorCanvasSurface extends StatelessWidget {
  const _EditorCanvasSurface({
    required this.controller,
    required this.template,
    required this.screenshotController,
    this.documentFirst = false,
    this.collaborationCoordinator,
  });

  final InkEditorController controller;
  final LibraryNoteTemplate template;
  final EditorRegionScreenshotController screenshotController;
  final bool documentFirst;
  final CollaborationSessionCoordinator? collaborationCoordinator;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: documentFirst
            ? BorderRadius.zero
            : BorderRadius.circular(32),
        border: Border.all(
          color: documentFirst
              ? const Color(0xFFF1E8DA)
              : const Color(0xFFD8D0C2),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: documentFirst
                ? const Color(0x14000000)
                : const Color(0x14000000),
            blurRadius: documentFirst ? 18 : 24,
            offset: Offset(0, documentFirst ? 8 : 14),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(documentFirst ? 0 : 18),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            InkCanvasViewport(
              repaintBoundaryKey: screenshotController.repaintBoundaryKey,
              builder:
                  (
                    BuildContext context,
                    ValueChanged<bool> onEditingInteractionChanged,
                  ) {
                    return Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        InkCanvas(
                          controller: controller,
                          paperTemplate: _canvasTemplateForLibraryTemplate(
                            template,
                          ),
                          onEditingInteractionChanged:
                              onEditingInteractionChanged,
                          borderRadius: documentFirst
                              ? BorderRadius.zero
                              : const BorderRadius.all(Radius.circular(28)),
                        ),
                        _CollaborationPreviewOverlay(
                          controller: controller,
                          coordinator: collaborationCoordinator,
                        ),
                      ],
                    );
                  },
            ),
            EditorRegionScreenshotOverlay(controller: screenshotController),
          ],
        ),
      ),
    );
  }
}

/// Rebuilds the remote realtime preview layer for collaboration sessions.
class _CollaborationPreviewOverlay extends StatelessWidget {
  /// Creates a collaboration preview overlay.
  const _CollaborationPreviewOverlay({
    required this.controller,
    required this.coordinator,
  });

  /// Editor whose active document and page scope the preview samples.
  final InkEditorController controller;

  /// Coordinator that owns the session-local remote preview store.
  final CollaborationSessionCoordinator? coordinator;

  @override
  Widget build(BuildContext context) {
    final CollaborationSessionCoordinator? activeCoordinator = coordinator;
    if (activeCoordinator == null) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: activeCoordinator,
      builder: (BuildContext context, Widget? child) {
        return _CollaborationPreviewPaintLayer(
          controller: controller,
          coordinator: activeCoordinator,
        );
      },
    );
  }
}

/// Paints filtered remote preview samples above the editable canvas.
class _CollaborationPreviewPaintLayer extends StatelessWidget {
  /// Creates a paint layer for active remote preview samples.
  const _CollaborationPreviewPaintLayer({
    required this.controller,
    required this.coordinator,
  });

  /// Editor whose active page is currently visible.
  final InkEditorController controller;

  /// Coordinator that supplies the latest remote preview samples.
  final CollaborationSessionCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    final Map<String, CollaborationPreviewSample> samples =
        Map<String, CollaborationPreviewSample>.fromEntries(
          coordinator.remotePreviewStore.latestSamples.entries.where((
            MapEntry<String, CollaborationPreviewSample> entry,
          ) {
            final CollaborationPreviewSample sample = entry.value;
            return sample.documentId == controller.document.id &&
                sample.pageId == controller.activePageId;
          }),
        );
    if (samples.isEmpty) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: CustomPaint(
        key: const Key('remote-collaboration-preview-overlay'),
        painter: _CollaborationPreviewPainter(
          samples: samples.values.toList(growable: false),
        ),
      ),
    );
  }
}

/// Renders collaboration preview sample markers.
class _CollaborationPreviewPainter extends CustomPainter {
  /// Creates a painter for remote preview samples.
  const _CollaborationPreviewPainter({required this.samples});

  /// Samples to render in canvas-local coordinates.
  final List<CollaborationPreviewSample> samples;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = _DocumentShellTokens.accent.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    for (final CollaborationPreviewSample sample in samples) {
      canvas.drawCircle(Offset(sample.x, sample.y), 4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CollaborationPreviewPainter oldDelegate) {
    return oldDelegate.samples != samples;
  }
}

/// First-stage inspector placeholder rendered from a panel contribution.
class _InspectorPlaceholderPanel extends StatelessWidget {
  const _InspectorPlaceholderPanel({
    required this.descriptor,
    required this.uiState,
    required this.extensionHostController,
    required this.extensionPanelDescriptors,
    required this.onExtensionPanelSelected,
  });

  final WorkbenchPanelContributionDescriptor descriptor;
  final InkEditorUiState uiState;
  final ExtensionHostController extensionHostController;
  final List<WorkbenchPanelContributionDescriptor> extensionPanelDescriptors;
  final ValueChanged<WorkbenchPanelContributionDescriptor>
  onExtensionPanelSelected;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F6F0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD8D0C2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.tune, size: 18, color: Color(0xFF38423D)),
                const SizedBox(width: 8),
                Text(
                  descriptor.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _InspectorValueRow(label: 'State', value: uiState.statusLabel),
            const SizedBox(height: 8),
            _InspectorValueRow(
              label: 'Active tool',
              value: uiState.selectedTool.label,
            ),
            const SizedBox(height: 8),
            _InspectorValueRow(
              label: 'Strokes',
              value: uiState.committedStrokeCount.toString(),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ExtensionManagerPanel(
                controller: extensionHostController,
                panelDescriptors: extensionPanelDescriptors,
                onPanelSelected: onExtensionPanelSelected,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Inspector',
              style: textTheme.bodySmall?.copyWith(
                color: const Color(0xFF5F6D66),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selected extension panel wrapper with a return action to the inspector list.
class _SelectedExtensionPanel extends StatelessWidget {
  const _SelectedExtensionPanel({
    required this.descriptor,
    required this.commandActions,
    required this.onReturnToInspector,
    required this.onCommandSelected,
    required this.child,
  });

  final WorkbenchPanelContributionDescriptor descriptor;

  /// Workbench command actions exposed while this panel session is active.
  final List<_ExtensionPanelCommandAction> commandActions;

  /// Navigates back to the extension inspector list.
  final VoidCallback onReturnToInspector;

  /// Routes a selected extension command through the workbench command router.
  final ValueChanged<WorkbenchCommandContributionDescriptor> onCommandSelected;

  /// Rendered extension panel content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Material(
            color: Colors.transparent,
            child: Row(
              children: <Widget>[
                Material(
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: 0.86),
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: IconButton(
                    key: const Key('extension-panel-back-button'),
                    tooltip: 'Back to inspector',
                    onPressed: onReturnToInspector,
                    icon: const Icon(Icons.arrow_back),
                  ),
                ),
                if (commandActions.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (final _ExtensionPanelCommandAction action
                                in commandActions)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: FilledButton.icon(
                                  key: Key(
                                    'extension-command-button-'
                                    '${action.descriptor.commandId}',
                                  ),
                                  onPressed: action.isEnabled
                                      ? () {
                                          onCommandSelected(action.descriptor);
                                        }
                                      : null,
                                  icon: const Icon(Icons.play_arrow),
                                  label: Text(action.descriptor.title),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Placeholder for unknown first-party panel descriptors.
class _UnsupportedWorkbenchPanel extends StatelessWidget {
  const _UnsupportedWorkbenchPanel({required this.descriptor});

  final WorkbenchPanelContributionDescriptor descriptor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '${descriptor.title} panel is unavailable',
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Label/value row for the inspector placeholder panel.
class _InspectorValueRow extends StatelessWidget {
  const _InspectorValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: const Color(0xFF5F6D66),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Maps library note templates onto canvas background treatments.
InkCanvasPaperTemplate _canvasTemplateForLibraryTemplate(
  LibraryNoteTemplate template,
) {
  switch (template) {
    case LibraryNoteTemplate.blank:
      return InkCanvasPaperTemplate.blank;
    case LibraryNoteTemplate.ruled:
      return InkCanvasPaperTemplate.ruled;
    case LibraryNoteTemplate.grid:
      return InkCanvasPaperTemplate.grid;
    case LibraryNoteTemplate.dotted:
      return InkCanvasPaperTemplate.dotted;
  }
}

class _WorkspacePlaceholder extends StatelessWidget {
  const _WorkspacePlaceholder({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}

class _WorkspaceFailureView extends StatelessWidget {
  const _WorkspaceFailureView({required this.failureSnapshot});

  final WorkspaceFailureSnapshot? failureSnapshot;

  @override
  Widget build(BuildContext context) {
    final String message = _failureMessage(failureSnapshot);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 42),
            const SizedBox(height: 12),
            Text(
              'Workspace session unavailable',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('workspace-retry-button'),
              onPressed: () {
                context.read<WorkspaceBloc>().add(const WorkspaceStarted());
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceToolbar extends StatelessWidget {
  const _WorkspaceToolbar({
    required this.controller,
    required this.uiState,
    required this.template,
    required this.cover,
    required this.contributionCatalog,
    required this.extensionHostController,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;

  @override
  Widget build(BuildContext context) {
    final WorkbenchCommandContributionDescriptor undoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.undo,
        );
    final WorkbenchCommandContributionDescriptor redoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.redo,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _ToolButton(
              key: const Key('pen-tool-button'),
              label: 'Pen',
              icon: Icons.edit_outlined,
              isActive: uiState.selectedTool == InkTool.pen,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.pen),
                );
              },
            ),
            _ToolButton(
              key: const Key('highlighter-tool-button'),
              label: 'Highlight',
              icon: Icons.auto_awesome_motion_outlined,
              isActive: uiState.selectedTool == InkTool.highlighter,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.highlighter),
                );
              },
            ),
            _ToolButton(
              key: const Key('eraser-tool-button'),
              label: 'Eraser',
              icon: _eraserToolIcon,
              isActive: uiState.selectedTool == InkTool.eraser,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.eraser),
                );
              },
            ),
            _ToolButton(
              key: const Key('selection-tool-button'),
              label: 'Select',
              icon: Icons.select_all,
              isActive: uiState.selectedTool == InkTool.selection,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.selection),
                );
              },
            ),
            OutlinedButton.icon(
              key: const Key('undo-button'),
              onPressed: uiState.canUndo
                  ? () {
                      _routeContributionCommand(
                        context: context,
                        contributionCatalog: contributionCatalog,
                        extensionHostController: extensionHostController,
                        commandId: undoContribution.commandId,
                      );
                    }
                  : null,
              icon: const Icon(Icons.undo),
              label: Text(undoContribution.title),
            ),
            OutlinedButton.icon(
              key: const Key('redo-button'),
              onPressed: uiState.canRedo
                  ? () {
                      _routeContributionCommand(
                        context: context,
                        contributionCatalog: contributionCatalog,
                        extensionHostController: extensionHostController,
                        commandId: redoContribution.commandId,
                      );
                    }
                  : null,
              icon: const Icon(Icons.redo),
              label: Text(redoContribution.title),
            ),
            _StatusPill(label: 'Status', value: uiState.statusLabel),
            _StatusPill(
              label: 'Strokes',
              value: uiState.committedStrokeCount.toString(),
            ),
            _StatusPill(label: 'Tool', value: uiState.selectedTool.label),
            _StatusPill(
              key: const Key('workspace-template-pill'),
              label: 'Template',
              value: template.label,
            ),
            _StatusPill(
              key: const Key('workspace-cover-pill'),
              label: 'Cover',
              value: cover.label,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (uiState.selectedTool == InkTool.pen ||
            uiState.selectedTool == InkTool.highlighter)
          _BrushWorkbench(controller: controller, uiState: uiState),
        if (uiState.selectedTool == InkTool.eraser) const _EraserWorkbench(),
        if (uiState.selectedTool == InkTool.selection)
          _SelectionWorkbench(controller: controller, uiState: uiState),
      ],
    );
  }
}

/// Wide-layout sidebar that hosts interactive workspace controls.
class _WorkspaceControlsSidebar extends StatelessWidget {
  const _WorkspaceControlsSidebar({
    required this.controller,
    required this.uiState,
    required this.template,
    required this.cover,
    required this.contributionCatalog,
    required this.extensionHostController,
  });

  final InkEditorController controller;
  final InkEditorUiState uiState;
  final LibraryNoteTemplate template;
  final LibraryNoteCover cover;
  final WorkbenchContributionCatalog contributionCatalog;
  final ExtensionHostController extensionHostController;

  @override
  Widget build(BuildContext context) {
    final WorkbenchCommandContributionDescriptor undoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.undo,
        );
    final WorkbenchCommandContributionDescriptor redoContribution =
        _requiredWorkspaceCommandContribution(
          contributionCatalog: contributionCatalog,
          commandId: WorkspaceContributionCommandIds.redo,
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F6F0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD8D0C2)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const _SidebarSectionTitle(label: 'Tools'),
            _ToolButton(
              key: const Key('pen-tool-button'),
              label: 'Pen',
              icon: Icons.edit_outlined,
              isActive: uiState.selectedTool == InkTool.pen,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.pen),
                );
              },
            ),
            const SizedBox(height: 8),
            _ToolButton(
              key: const Key('highlighter-tool-button'),
              label: 'Highlight',
              icon: Icons.auto_awesome_motion_outlined,
              isActive: uiState.selectedTool == InkTool.highlighter,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.highlighter),
                );
              },
            ),
            const SizedBox(height: 8),
            _ToolButton(
              key: const Key('eraser-tool-button'),
              label: 'Eraser',
              icon: _eraserToolIcon,
              isActive: uiState.selectedTool == InkTool.eraser,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.eraser),
                );
              },
            ),
            const SizedBox(height: 8),
            _ToolButton(
              key: const Key('selection-tool-button'),
              label: 'Select',
              icon: Icons.select_all,
              isActive: uiState.selectedTool == InkTool.selection,
              onPressed: () {
                context.read<WorkspaceBloc>().add(
                  const WorkspaceToolSelected(tool: InkTool.selection),
                );
              },
            ),
            const SizedBox(height: 16),
            const _SidebarSectionTitle(label: 'History'),
            OutlinedButton.icon(
              key: const Key('undo-button'),
              onPressed: uiState.canUndo
                  ? () {
                      _routeContributionCommand(
                        context: context,
                        contributionCatalog: contributionCatalog,
                        extensionHostController: extensionHostController,
                        commandId: undoContribution.commandId,
                      );
                    }
                  : null,
              icon: const Icon(Icons.undo),
              label: Text(undoContribution.title),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('redo-button'),
              onPressed: uiState.canRedo
                  ? () {
                      _routeContributionCommand(
                        context: context,
                        contributionCatalog: contributionCatalog,
                        extensionHostController: extensionHostController,
                        commandId: redoContribution.commandId,
                      );
                    }
                  : null,
              icon: const Icon(Icons.redo),
              label: Text(redoContribution.title),
            ),
            const SizedBox(height: 16),
            const _SidebarSectionTitle(label: 'State'),
            _StatusPill(label: 'Status', value: uiState.statusLabel),
            const SizedBox(height: 8),
            _StatusPill(
              label: 'Strokes',
              value: uiState.committedStrokeCount.toString(),
            ),
            const SizedBox(height: 8),
            _StatusPill(label: 'Tool', value: uiState.selectedTool.label),
            const SizedBox(height: 8),
            _StatusPill(
              key: const Key('workspace-template-pill'),
              label: 'Template',
              value: template.label,
            ),
            const SizedBox(height: 8),
            _StatusPill(
              key: const Key('workspace-cover-pill'),
              label: 'Cover',
              value: cover.label,
            ),
            const SizedBox(height: 16),
            if (uiState.selectedTool == InkTool.pen ||
                uiState.selectedTool == InkTool.highlighter)
              _SidebarControlGroup(
                child: _BrushWorkbench(
                  controller: controller,
                  uiState: uiState,
                ),
              ),
            if (uiState.selectedTool == InkTool.eraser)
              const _SidebarControlGroup(child: _EraserWorkbench()),
            if (uiState.selectedTool == InkTool.selection)
              _SidebarControlGroup(
                child: _SelectionWorkbench(
                  controller: controller,
                  uiState: uiState,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small heading for groups inside the wide controls sidebar.
class _SidebarSectionTitle extends StatelessWidget {
  const _SidebarSectionTitle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: const Color(0xFF4D5B55),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Adds spacing around contextual controls inside the wide sidebar.
class _SidebarControlGroup extends StatelessWidget {
  const _SidebarControlGroup({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.only(top: 2), child: child);
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required super.key,
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isActive) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text('$label Active'),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

WorkbenchCommandContributionDescriptor _requiredWorkspaceCommandContribution({
  required WorkbenchContributionCatalog contributionCatalog,
  required String commandId,
}) {
  final WorkbenchCommandContributionDescriptor? contribution =
      contributionCatalog.commandByCommandId(commandId);
  if (contribution != null) {
    return contribution;
  }
  return createDefaultWorkspaceContributionCatalog().commandByCommandId(
    commandId,
  )!;
}

void _routeContributionCommand({
  required BuildContext context,
  required WorkbenchContributionCatalog contributionCatalog,
  required ExtensionHostController extensionHostController,
  required String commandId,
}) {
  final WorkspaceContributionCommandInvocationResult result =
      WorkspaceContributionCommandInvocationRouter(
        catalog: contributionCatalog,
        commandRouter: const WorkspaceContributionCommandRouter(),
        widgetCommandDispatcher: ExtensionWidgetCommandDispatcher(
          sessionRegistry: extensionHostController.sessionRegistry,
          isExtensionEnabled: extensionHostController.isExtensionEnabled,
        ),
        diagnosticSink: extensionHostController.recordDiagnostic,
      ).invoke(commandId: commandId);
  final WorkspaceEvent? workspaceEvent = result.event;
  if (workspaceEvent == null) {
    return;
  }
  context.read<WorkspaceBloc>().add(workspaceEvent);
}

class _BrushWorkbench extends StatelessWidget {
  const _BrushWorkbench({required this.controller, required this.uiState});

  final InkEditorController controller;
  final InkEditorUiState uiState;

  @override
  Widget build(BuildContext context) {
    final InkBrushStyle brushStyle = uiState.selectedBrushStyle;
    final List<_BrushPresetDefinition> presets = _presetsForTool(
      uiState.selectedTool,
    );

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[
        _StatusPill(label: 'Size', value: brushStyle.size.toStringAsFixed(1)),
        _StatusPill(
          label: 'Opacity',
          value: brushStyle.opacity.toStringAsFixed(2),
        ),
        OutlinedButton(
          key: const Key('brush-size-decrease-button'),
          onPressed: () {
            controller.updateBrushStyle(
              brushStyle: brushStyle.copyWith(
                size: (brushStyle.size - 1.0).clamp(1.0, 18.0).toDouble(),
              ),
            );
          },
          child: const Text('Size -'),
        ),
        OutlinedButton(
          key: const Key('brush-size-increase-button'),
          onPressed: () {
            controller.updateBrushStyle(
              brushStyle: brushStyle.copyWith(
                size: (brushStyle.size + 1.0).clamp(1.0, 18.0).toDouble(),
              ),
            );
          },
          child: const Text('Size +'),
        ),
        OutlinedButton(
          key: const Key('brush-opacity-toggle-button'),
          onPressed: () {
            controller.updateBrushStyle(
              brushStyle: brushStyle.copyWith(
                opacity: brushStyle.opacity > 0.7 ? 0.45 : 1.0,
              ),
            );
          },
          child: const Text('Opacity'),
        ),
        ..._colorButtons(
          selectedTool: uiState.selectedTool,
          currentBrushStyle: brushStyle,
          controller: controller,
        ),
        ...presets.map((_BrushPresetDefinition preset) {
          return OutlinedButton(
            key: Key(preset.key),
            onPressed: () {
              controller.applyBrushPreset(
                presetId: preset.id,
                brushStyle: preset.brushStyle,
              );
            },
            child: Text(preset.label),
          );
        }),
      ],
    );
  }
}

class _EraserWorkbench extends StatelessWidget {
  /// Creates the eraser control summary for whole-stroke deletion.
  const _EraserWorkbench();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[const _StatusPill(label: 'Mode', value: 'Stroke')],
    );
  }
}

class _SelectionWorkbench extends StatelessWidget {
  const _SelectionWorkbench({required this.controller, required this.uiState});

  final InkEditorController controller;
  final InkEditorUiState uiState;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[
        _StatusPill(
          label: 'Selected',
          value: uiState.selectedObjectCount.toString(),
        ),
        OutlinedButton(
          key: const Key('selection-move-left-button'),
          onPressed: uiState.hasSelection
              ? () {
                  controller.translateSelection(
                    translation: const Offset(-12, 0),
                  );
                }
              : null,
          child: const Text('Move Left'),
        ),
        OutlinedButton(
          key: const Key('selection-move-right-button'),
          onPressed: uiState.hasSelection
              ? () {
                  controller.translateSelection(
                    translation: const Offset(12, 0),
                  );
                }
              : null,
          child: const Text('Move Right'),
        ),
        OutlinedButton(
          key: const Key('selection-delete-button'),
          onPressed: uiState.hasSelection ? controller.deleteSelection : null,
          child: const Text('Delete'),
        ),
        OutlinedButton(
          key: const Key('selection-clear-button'),
          onPressed: uiState.hasSelection ? controller.clearSelection : null,
          child: const Text('Clear'),
        ),
      ],
    );
  }
}

List<Widget> _colorButtons({
  required InkTool selectedTool,
  required InkBrushStyle currentBrushStyle,
  required InkEditorController controller,
}) {
  final List<int> colorValues = selectedTool == InkTool.pen
      ? <int>[0xFF1F5C4F, 0xFFB64A4A, 0xFF3057C7]
      : <int>[0xFFF2D36B, 0xFFFFB86C, 0xFF8FE3C7];

  return colorValues
      .map((int colorValue) {
        final bool isSelected = currentBrushStyle.colorValue == colorValue;
        return OutlinedButton(
          key: Key('${selectedTool.name}-color-$colorValue'),
          style: OutlinedButton.styleFrom(
            backgroundColor: Color(
              colorValue,
            ).withValues(alpha: isSelected ? 0.32 : 0.18),
          ),
          onPressed: () {
            controller.updateBrushStyle(
              brushStyle: currentBrushStyle.copyWith(colorValue: colorValue),
            );
          },
          child: Text(isSelected ? 'Color Active' : 'Color'),
        );
      })
      .toList(growable: false);
}

List<_BrushPresetDefinition> _presetsForTool(InkTool tool) {
  if (tool == InkTool.highlighter) {
    return const <_BrushPresetDefinition>[
      _BrushPresetDefinition(
        id: 'highlight-lecture',
        key: 'highlight-preset-button',
        label: 'Lecture Highlight',
        brushStyle: InkBrushStyle(
          tool: InkTool.highlighter,
          colorValue: 0xFFF2D36B,
          size: 9.0,
          opacity: 0.45,
        ),
      ),
      _BrushPresetDefinition(
        id: 'highlight-focus',
        key: 'focus-preset-button',
        label: 'Focus Highlight',
        brushStyle: InkBrushStyle(
          tool: InkTool.highlighter,
          colorValue: 0xFF8FE3C7,
          size: 12.0,
          opacity: 0.38,
        ),
      ),
    ];
  }

  return const <_BrushPresetDefinition>[
    _BrushPresetDefinition(
      id: 'pen-fine',
      key: 'fine-preset-button',
      label: 'Fine Pen',
      brushStyle: InkBrushStyle(
        tool: InkTool.pen,
        colorValue: 0xFF1F5C4F,
        size: 2.5,
        opacity: 1.0,
      ),
    ),
    _BrushPresetDefinition(
      id: 'pen-bold',
      key: 'bold-preset-button',
      label: 'Bold Pen',
      brushStyle: InkBrushStyle(
        tool: InkTool.pen,
        colorValue: 0xFF3057C7,
        size: 5.0,
        opacity: 1.0,
      ),
    ),
  ];
}

class _BrushPresetDefinition {
  const _BrushPresetDefinition({
    required this.id,
    required this.key,
    required this.label,
    required this.brushStyle,
  });

  final String id;
  final String key;
  final String label;
  final InkBrushStyle brushStyle;
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF2EEE5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD8D0C2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text.rich(
          TextSpan(
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: const Color(0xFF2A332F)),
            children: <InlineSpan>[
              TextSpan(
                text: '$label ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: value),
            ],
          ),
        ),
      ),
    );
  }
}

String _failureMessage(WorkspaceFailureSnapshot? failureSnapshot) {
  if (failureSnapshot == null) {
    return 'Workspace startup failed.';
  }
  if (failureSnapshot.message != null && failureSnapshot.message!.isNotEmpty) {
    return failureSnapshot.message!;
  }
  if (failureSnapshot.rejectionReason != null) {
    return 'Controller rejected ${failureSnapshot.operation}: '
        '${failureSnapshot.rejectionReason!.name}.';
  }
  return 'Workspace operation failed: ${failureSnapshot.operation}.';
}
