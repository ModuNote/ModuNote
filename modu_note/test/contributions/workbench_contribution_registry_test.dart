import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';

WorkbenchContribution _commandContribution({
  required String id,
  required String commandId,
  required String title,
  int order = 0,
  void Function()? activate,
  void Function()? deactivate,
}) {
  return WorkbenchContribution(
    descriptor: WorkbenchCommandContributionDescriptor(
      id: id,
      commandId: commandId,
      title: title,
      order: order,
    ),
    activate: activate ?? () {},
    deactivate: deactivate ?? () {},
  );
}

/// Verifies contribution registry validation, ordering, and lifecycle behavior.
void main() {
  test('builds an immutable catalog ordered by order then registration', () {
    final WorkbenchContributionRegistry registry =
        WorkbenchContributionRegistry();
    addTearDown(registry.dispose);

    registry.register(
      _commandContribution(
        id: 'modunote.command.third',
        commandId: 'editor.command.third',
        title: 'Third',
        order: 20,
      ),
    );
    registry.register(
      _commandContribution(
        id: 'modunote.command.first',
        commandId: 'editor.command.first',
        title: 'First',
        order: 10,
      ),
    );
    registry.register(
      _commandContribution(
        id: 'modunote.command.second',
        commandId: 'editor.command.second',
        title: 'Second',
        order: 10,
      ),
    );

    final List<String> orderedIds = registry.catalog.descriptors
        .map((WorkbenchContributionDescriptor descriptor) {
          return descriptor.id;
        })
        .toList(growable: false);

    expect(orderedIds, <String>[
      'modunote.command.first',
      'modunote.command.second',
      'modunote.command.third',
    ]);
    expect(() {
      registry.catalog.descriptors.add(
        const WorkbenchCommandContributionDescriptor(
          id: 'modunote.command.extra',
          commandId: 'editor.command.extra',
          title: 'Extra',
        ),
      );
    }, throwsUnsupportedError);
  });

  test('rejects duplicate and malformed contribution identifiers', () {
    final WorkbenchContributionRegistry registry =
        WorkbenchContributionRegistry();
    addTearDown(registry.dispose);

    final WorkbenchContributionRegistrationResult accepted = registry.register(
      _commandContribution(
        id: 'modunote.command.valid',
        commandId: 'editor.command.valid',
        title: 'Valid',
      ),
    );
    final WorkbenchContributionRegistrationResult duplicate = registry.register(
      _commandContribution(
        id: 'modunote.command.valid',
        commandId: 'editor.command.duplicate',
        title: 'Duplicate',
      ),
    );
    final WorkbenchContributionRegistrationResult malformed = registry.register(
      _commandContribution(
        id: 'Invalid Identifier',
        commandId: 'editor.command.invalid',
        title: 'Invalid',
      ),
    );

    expect(accepted.isAccepted, isTrue);
    expect(duplicate.isAccepted, isFalse);
    expect(
      (duplicate as WorkbenchContributionRegistrationRejected).reason,
      'duplicate-contribution-id',
    );
    expect(malformed.isAccepted, isFalse);
    expect(registry.catalog.descriptors, hasLength(1));
  });

  test('activates accepted contributions and deactivates them once', () {
    final WorkbenchContributionRegistry registry =
        WorkbenchContributionRegistry();
    int activateCount = 0;
    int deactivateCount = 0;

    final WorkbenchContributionRegistrationResult result = registry.register(
      _commandContribution(
        id: 'modunote.command.lifecycle',
        commandId: 'editor.command.lifecycle',
        title: 'Lifecycle',
        activate: () {
          activateCount += 1;
        },
        deactivate: () {
          deactivateCount += 1;
        },
      ),
    );

    expect(result.isAccepted, isTrue);
    expect(activateCount, 1);

    final WorkbenchContributionRegistration registration =
        (result as WorkbenchContributionRegistrationAccepted).registration;
    registration.dispose();
    registration.dispose();
    registry.dispose();
    registry.dispose();

    expect(deactivateCount, 1);
    expect(registry.catalog.descriptors, isEmpty);
  });

  test('isolates activation failure without corrupting the catalog', () {
    final WorkbenchContributionRegistry registry =
        WorkbenchContributionRegistry();
    addTearDown(registry.dispose);

    final WorkbenchContributionRegistrationResult failed = registry.register(
      WorkbenchContribution(
        descriptor: const WorkbenchCommandContributionDescriptor(
          id: 'modunote.command.fails',
          commandId: 'editor.command.fails',
          title: 'Fails',
        ),
        activate: () {
          throw StateError('activation failed');
        },
      ),
    );
    final WorkbenchContributionRegistrationResult accepted = registry.register(
      _commandContribution(
        id: 'modunote.command.survives',
        commandId: 'editor.command.survives',
        title: 'Survives',
      ),
    );

    expect(failed.isAccepted, isFalse);
    expect(
      (failed as WorkbenchContributionRegistrationRejected).reason,
      'activation-failed',
    );
    expect(accepted.isAccepted, isTrue);
    expect(registry.catalog.descriptors.single.id, 'modunote.command.survives');
  });

  test(
    'continues registry disposal after one contribution deactivation fails',
    () {
      final WorkbenchContributionRegistry registry =
          WorkbenchContributionRegistry();
      int deactivateCount = 0;

      registry.register(
        _commandContribution(
          id: 'modunote.command.bad-deactivate',
          commandId: 'editor.command.bad-deactivate',
          title: 'Bad deactivate',
          deactivate: () {
            throw StateError('deactivation failed');
          },
        ),
      );
      registry.register(
        _commandContribution(
          id: 'modunote.command.good-deactivate',
          commandId: 'editor.command.good-deactivate',
          title: 'Good deactivate',
          deactivate: () {
            deactivateCount += 1;
          },
        ),
      );

      registry.dispose();

      expect(deactivateCount, 1);
      expect(registry.catalog.descriptors, isEmpty);
    },
  );
}
