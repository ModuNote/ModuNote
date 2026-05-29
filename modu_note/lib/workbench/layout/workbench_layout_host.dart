import 'package:modu_note/contributions/workbench_contribution.dart';

/// First-stage width below which auxiliary panes are hidden.
const double workbenchCompactBreakpoint = 900;

/// Stable pane identifiers used by the workbench layout host.
abstract final class WorkbenchPaneIds {
  /// Left-side workbench controls pane identifier.
  static const String controls = 'workbench.controls';

  /// Primary editor pane identifier.
  static const String editor = 'workbench.editor';

  /// Auxiliary inspector pane identifier.
  static const String inspector = 'workbench.inspector';

  /// Bottom runtime panel identifier.
  static const String bottomPanel = 'workbench.bottomPanel';
}

/// Selects the deterministic auxiliary panel for the first-stage pane layout.
WorkbenchPanelContributionDescriptor? selectAuxiliaryPanelContribution(
  WorkbenchContributionCatalog catalog,
) {
  final List<WorkbenchContributionDescriptor> panelDescriptors = catalog
      .descriptorsOfKind(WorkbenchContributionKind.panel);
  for (final WorkbenchContributionDescriptor descriptor in panelDescriptors) {
    if (descriptor case final WorkbenchPanelContributionDescriptor panel
        when panel.placementHints.contains(
          WorkbenchContributionPlacementHint.rightPanel,
        )) {
      return panel;
    }
  }
  for (final WorkbenchContributionDescriptor descriptor in panelDescriptors) {
    if (descriptor case final WorkbenchPanelContributionDescriptor panel
        when panel.placementHints.isEmpty) {
      return panel;
    }
  }
  return null;
}

/// Selects the deterministic bottom panel contribution for the layout host.
WorkbenchPanelContributionDescriptor? selectBottomPanelContribution(
  WorkbenchContributionCatalog catalog,
) {
  final List<WorkbenchContributionDescriptor> panelDescriptors = catalog
      .descriptorsOfKind(WorkbenchContributionKind.panel);
  for (final WorkbenchContributionDescriptor descriptor in panelDescriptors) {
    if (descriptor case final WorkbenchPanelContributionDescriptor panel
        when panel.placementHints.contains(
          WorkbenchContributionPlacementHint.bottomPanel,
        )) {
      return panel;
    }
  }
  return null;
}

/// Returns whether the wide pane layout should be used for a viewport width.
bool shouldUseWideWorkbenchPaneLayout(double width) {
  return width >= workbenchCompactBreakpoint;
}
