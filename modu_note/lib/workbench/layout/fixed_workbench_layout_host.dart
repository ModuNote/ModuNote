import 'package:flutter/material.dart';
import 'package:modu_note/workbench/layout/panes_workbench_layout_host.dart';

/// Workbench-owned fixed layout facade for pane-based workspace surfaces.
class FixedWorkbenchLayoutHost extends StatelessWidget {
  /// Creates a fixed workbench arrangement without exposing concrete panes APIs.
  const FixedWorkbenchLayoutHost({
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
  Widget build(BuildContext context) {
    return PanesWorkbenchLayoutHost(
      controlsPanel: controlsPanel,
      editorRegion: editorRegion,
      auxiliaryPanel: auxiliaryPanel,
      bottomPanel: bottomPanel,
    );
  }
}
