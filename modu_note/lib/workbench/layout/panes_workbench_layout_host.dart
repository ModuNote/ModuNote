import 'package:flutter/material.dart';
import 'package:modu_note/workbench/layout/workbench_layout_host.dart';
import 'package:panes/panes.dart';

/// Panes-backed implementation of the fixed first-stage workbench layout.
class PanesWorkbenchLayoutHost extends StatefulWidget {
  /// Creates a panes-backed layout host.
  const PanesWorkbenchLayoutHost({
    super.key,
    this.controlsPanel,
    required this.editorRegion,
    this.auxiliaryPanel,
    this.bottomPanel,
  });

  /// Optional left-side controls panel region.
  final Widget? controlsPanel;

  /// Primary editor region.
  final Widget editorRegion;

  /// Optional right-side auxiliary panel region.
  final Widget? auxiliaryPanel;

  /// Optional bottom panel region.
  final Widget? bottomPanel;

  @override
  State<PanesWorkbenchLayoutHost> createState() {
    return _PanesWorkbenchLayoutHostState();
  }
}

class _PanesWorkbenchLayoutHostState extends State<PanesWorkbenchLayoutHost> {
  late final PaneController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PaneController(
      entries: <PaneEntry>[
        PaneEntry(
          id: WorkbenchPaneIds.controls,
          visible: widget.controlsPanel != null,
          initialSize: PaneSize.pixel(236),
          minSize: PaneSize.pixel(200),
          maxSize: PaneSize.pixel(300),
          resizeBehavior: ResizeBehavior.fixed,
        ),
        PaneEntry(
          id: WorkbenchPaneIds.editor,
          initialSize: PaneSize.fraction(1),
        ),
        PaneEntry(
          id: WorkbenchPaneIds.inspector,
          visible: widget.auxiliaryPanel != null,
          initialSize: PaneSize.pixel(300),
          minSize: PaneSize.pixel(220),
          maxSize: PaneSize.pixel(380),
          resizeBehavior: ResizeBehavior.fixed,
        ),
      ],
    );
  }

  @override
  void didUpdateWidget(PanesWorkbenchLayoutHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPaneVisibility(
      paneId: WorkbenchPaneIds.controls,
      wasVisible: oldWidget.controlsPanel != null,
      isVisible: widget.controlsPanel != null,
    );
    _syncPaneVisibility(
      paneId: WorkbenchPaneIds.inspector,
      wasVisible: oldWidget.auxiliaryPanel != null,
      isVisible: widget.auxiliaryPanel != null,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget paneRegion = _buildPaneRegion();
    if (widget.bottomPanel == null) {
      return paneRegion;
    }
    return Column(
      children: <Widget>[
        Expanded(child: paneRegion),
        const SizedBox(height: 12),
        SizedBox(height: 230, child: widget.bottomPanel),
      ],
    );
  }

  Widget _buildPaneRegion() {
    if (widget.controlsPanel == null && widget.auxiliaryPanel == null) {
      return SizedBox.expand(child: widget.editorRegion);
    }
    return MultiPane(
      direction: Axis.horizontal,
      controller: _controller,
      animationDuration: Duration.zero,
      paneBuilder:
          (BuildContext context, String paneId, double animationProgress) {
            switch (paneId) {
              case WorkbenchPaneIds.controls:
                return widget.controlsPanel ?? const SizedBox.shrink();
              case WorkbenchPaneIds.editor:
                return widget.editorRegion;
              case WorkbenchPaneIds.inspector:
                return widget.auxiliaryPanel ?? const SizedBox.shrink();
              default:
                return const SizedBox.shrink();
            }
          },
    );
  }

  void _syncPaneVisibility({
    required String paneId,
    required bool wasVisible,
    required bool isVisible,
  }) {
    if (wasVisible == isVisible) {
      return;
    }
    if (isVisible) {
      _controller.show(paneId);
    } else {
      _controller.hide(paneId);
    }
  }
}
