import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/workbench/layout/workbench_layout_host.dart';

/// Verifies package-agnostic workbench layout selection behavior.
void main() {
  test('selects the first right-panel contribution in catalog order', () {
    final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
      descriptors: const <WorkbenchContributionDescriptor>[
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.secondary',
          title: 'Secondary',
          order: 20,
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.rightPanel,
          ],
        ),
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.inspector',
          title: 'Inspector',
          order: 10,
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.rightPanel,
          ],
        ),
      ],
    );

    final WorkbenchPanelContributionDescriptor? selected =
        selectAuxiliaryPanelContribution(catalog);

    expect(selected?.id, 'modunote.panel.secondary');
  });

  test('falls back to a panel without placement hints', () {
    final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
      descriptors: const <WorkbenchContributionDescriptor>[
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.generic',
          title: 'Generic',
        ),
      ],
    );

    final WorkbenchPanelContributionDescriptor? selected =
        selectAuxiliaryPanelContribution(catalog);

    expect(selected?.id, 'modunote.panel.generic');
  });

  test('returns null when the catalog has no eligible panel', () {
    final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
      descriptors: const <WorkbenchContributionDescriptor>[
        WorkbenchCommandContributionDescriptor(
          id: 'modunote.command.undo',
          commandId: 'editor.history.undo',
          title: 'Undo',
        ),
      ],
    );

    expect(selectAuxiliaryPanelContribution(catalog), isNull);
  });

  test('selects the first bottom-panel contribution in catalog order', () {
    final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
      descriptors: const <WorkbenchContributionDescriptor>[
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.runtime',
          title: 'Runtime',
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.bottomPanel,
          ],
        ),
      ],
    );

    final WorkbenchPanelContributionDescriptor? selected =
        selectBottomPanelContribution(catalog);

    expect(selected?.id, 'modunote.panel.runtime');
  });

  test('uses the first-stage compact breakpoint', () {
    expect(shouldUseWideWorkbenchPaneLayout(899), isFalse);
    expect(shouldUseWideWorkbenchPaneLayout(900), isTrue);
  });

  test(
    'selects one deterministic auxiliary panel when multiple are eligible',
    () {
      final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
        descriptors: const <WorkbenchContributionDescriptor>[
          WorkbenchPanelContributionDescriptor(
            id: 'modunote.panel.first',
            title: 'First',
            placementHints: <WorkbenchContributionPlacementHint>[
              WorkbenchContributionPlacementHint.rightPanel,
            ],
          ),
          WorkbenchPanelContributionDescriptor(
            id: 'modunote.panel.second',
            title: 'Second',
            order: 10,
            placementHints: <WorkbenchContributionPlacementHint>[
              WorkbenchContributionPlacementHint.rightPanel,
            ],
          ),
        ],
      );

      final WorkbenchPanelContributionDescriptor? selected =
          selectAuxiliaryPanelContribution(catalog);

      expect(selected?.id, 'modunote.panel.first');
    },
  );

  test('keeps bottom-panel selection separate from auxiliary selection', () {
    final WorkbenchContributionCatalog catalog = WorkbenchContributionCatalog(
      descriptors: const <WorkbenchContributionDescriptor>[
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.runtime',
          title: 'Runtime',
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.bottomPanel,
          ],
        ),
        WorkbenchPanelContributionDescriptor(
          id: 'modunote.panel.left',
          title: 'Left',
          placementHints: <WorkbenchContributionPlacementHint>[
            WorkbenchContributionPlacementHint.leftPanel,
          ],
        ),
      ],
    );

    expect(selectAuxiliaryPanelContribution(catalog), isNull);
    expect(
      selectBottomPanelContribution(catalog)?.id,
      'modunote.panel.runtime',
    );
  });
}
