/// Workbench-visible contribution contracts and registry primitives.
library;

/// Stable identifier pattern used for contribution and command IDs.
final RegExp _stableIdentifierPattern = RegExp(
  r'^[a-z][a-z0-9]*(?:[._-][a-z0-9]+)+$',
);

/// Kind of workbench contribution exposed through the catalog.
enum WorkbenchContributionKind {
  /// A workbench panel that can be rendered by a future layout host.
  panel,

  /// A command that can be routed by the workbench.
  command,

  /// A toolbar entry that can be rendered by the workbench shell.
  toolbar,
}

/// Coarse placement hint for future workbench layout consumers.
enum WorkbenchContributionPlacementHint {
  /// Primary workspace toolbar area.
  primaryToolbar,

  /// Secondary workspace toolbar area.
  secondaryToolbar,

  /// Left-side panel region in a future split layout.
  leftPanel,

  /// Right-side panel region in a future split layout.
  rightPanel,

  /// Bottom panel region in a future split layout.
  bottomPanel,
}

/// Base descriptor shared by all workbench contributions.
abstract class WorkbenchContributionDescriptor {
  /// Creates a contribution descriptor.
  const WorkbenchContributionDescriptor({
    required this.id,
    required this.kind,
    required this.title,
    this.description,
    this.order = 0,
    this.placementHints = const <WorkbenchContributionPlacementHint>[],
    this.metadata = const <String, Object?>{},
  });

  /// Stable contribution identifier.
  final String id;

  /// Contribution kind used to filter the catalog.
  final WorkbenchContributionKind kind;

  /// User-visible title for the contribution.
  final String title;

  /// Optional user-visible or diagnostic description.
  final String? description;

  /// Numeric order used before registration order.
  final int order;

  /// Optional coarse placement hints for future layout consumers.
  final List<WorkbenchContributionPlacementHint> placementHints;

  /// Host-owned non-rendering metadata used by contribution adapters.
  final Map<String, Object?> metadata;
}

/// Descriptor for a workbench panel contribution.
final class WorkbenchPanelContributionDescriptor
    extends WorkbenchContributionDescriptor {
  /// Creates a panel contribution descriptor.
  const WorkbenchPanelContributionDescriptor({
    required super.id,
    required super.title,
    super.description,
    super.order,
    super.placementHints,
    super.metadata,
  }) : super(kind: WorkbenchContributionKind.panel);
}

/// Descriptor for an editor-agnostic workbench command contribution.
final class WorkbenchCommandContributionDescriptor
    extends WorkbenchContributionDescriptor {
  /// Creates a command contribution descriptor.
  const WorkbenchCommandContributionDescriptor({
    required super.id,
    required this.commandId,
    required super.title,
    super.description,
    super.order,
    super.placementHints,
    super.metadata,
  }) : super(kind: WorkbenchContributionKind.command);

  /// Stable editor-agnostic command identifier routed by the workbench.
  final String commandId;
}

/// Descriptor for a toolbar entry contribution.
final class WorkbenchToolbarContributionDescriptor
    extends WorkbenchContributionDescriptor {
  /// Creates a toolbar entry contribution descriptor.
  const WorkbenchToolbarContributionDescriptor({
    required super.id,
    required this.commandId,
    required super.title,
    this.iconName,
    super.description,
    super.order,
    super.placementHints,
    super.metadata,
  }) : super(kind: WorkbenchContributionKind.toolbar);

  /// Stable command identifier invoked by this toolbar entry.
  final String commandId;

  /// Optional symbolic icon name resolved by the workbench UI layer.
  final String? iconName;
}

/// Contribution lifecycle callback type.
typedef WorkbenchContributionLifecycleCallback = void Function();

/// One workbench contribution registered into a catalog.
class WorkbenchContribution {
  /// Creates a workbench contribution with optional lifecycle callbacks.
  const WorkbenchContribution({
    required this.descriptor,
    this.activate = _noopLifecycleCallback,
    this.deactivate = _noopLifecycleCallback,
  });

  /// Descriptor exposed to the workbench catalog.
  final WorkbenchContributionDescriptor descriptor;

  /// Called once when the registry accepts the contribution.
  final WorkbenchContributionLifecycleCallback activate;

  /// Called once when the accepted registration is disposed.
  final WorkbenchContributionLifecycleCallback deactivate;
}

/// Immutable ordered contribution catalog.
class WorkbenchContributionCatalog {
  /// Creates an immutable contribution catalog.
  WorkbenchContributionCatalog({
    required Iterable<WorkbenchContributionDescriptor> descriptors,
  }) : descriptors = List<WorkbenchContributionDescriptor>.unmodifiable(
         descriptors,
       );

  /// Ordered contribution descriptors.
  final List<WorkbenchContributionDescriptor> descriptors;

  /// Returns descriptors of the provided contribution kind.
  List<WorkbenchContributionDescriptor> descriptorsOfKind(
    WorkbenchContributionKind kind,
  ) {
    return descriptors
        .where((WorkbenchContributionDescriptor descriptor) {
          return descriptor.kind == kind;
        })
        .toList(growable: false);
  }

  /// Finds a command contribution by its routed command identifier.
  WorkbenchCommandContributionDescriptor? commandByCommandId(String commandId) {
    for (final WorkbenchContributionDescriptor descriptor in descriptors) {
      if (descriptor case final WorkbenchCommandContributionDescriptor command
          when command.commandId == commandId) {
        return command;
      }
    }
    return null;
  }
}

/// Result returned from a contribution registration attempt.
sealed class WorkbenchContributionRegistrationResult {
  /// Creates a registration result.
  const WorkbenchContributionRegistrationResult();

  /// Whether the contribution was accepted.
  bool get isAccepted;
}

/// Successful contribution registration result.
final class WorkbenchContributionRegistrationAccepted
    extends WorkbenchContributionRegistrationResult {
  /// Creates an accepted registration result.
  const WorkbenchContributionRegistrationAccepted({required this.registration});

  /// Accepted registration handle.
  final WorkbenchContributionRegistration registration;

  @override
  bool get isAccepted {
    return true;
  }
}

/// Failed contribution registration result.
final class WorkbenchContributionRegistrationRejected
    extends WorkbenchContributionRegistrationResult {
  /// Creates a rejected registration result.
  const WorkbenchContributionRegistrationRejected({required this.reason});

  /// Stable rejection reason suitable for tests and diagnostics.
  final String reason;

  @override
  bool get isAccepted {
    return false;
  }
}

/// Disposable registration handle for one accepted contribution.
class WorkbenchContributionRegistration {
  WorkbenchContributionRegistration._({
    required WorkbenchContribution contribution,
    required WorkbenchContributionLifecycleCallback disposeCallback,
  }) : descriptor = contribution.descriptor,
       _disposeCallback = disposeCallback;

  /// Descriptor owned by this registration.
  final WorkbenchContributionDescriptor descriptor;

  final WorkbenchContributionLifecycleCallback _disposeCallback;
  bool _isDisposed = false;

  /// Whether this registration has already been disposed.
  bool get isDisposed {
    return _isDisposed;
  }

  /// Disposes the registration exactly once.
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    try {
      _disposeCallback();
    } catch (_) {
      return;
    }
  }
}

/// Registry that validates, activates, orders, and disposes contributions.
class WorkbenchContributionRegistry {
  final List<_RegisteredWorkbenchContribution> _registrations =
      <_RegisteredWorkbenchContribution>[];
  int _nextRegistrationOrder = 0;
  bool _isDisposed = false;

  /// Ordered active contribution catalog.
  WorkbenchContributionCatalog get catalog {
    final List<_RegisteredWorkbenchContribution> activeRegistrations =
        _registrations.where((_RegisteredWorkbenchContribution registration) {
          return !registration.handle.isDisposed;
        }).toList();
    activeRegistrations.sort(_compareRegistrations);
    return WorkbenchContributionCatalog(
      descriptors: activeRegistrations.map((
        _RegisteredWorkbenchContribution registration,
      ) {
        return registration.contribution.descriptor;
      }),
    );
  }

  /// Registers one contribution if validation and activation succeed.
  WorkbenchContributionRegistrationResult register(
    WorkbenchContribution contribution,
  ) {
    if (_isDisposed) {
      return const WorkbenchContributionRegistrationRejected(
        reason: 'registry-disposed',
      );
    }
    final String? validationFailure = _validateContribution(contribution);
    if (validationFailure != null) {
      return WorkbenchContributionRegistrationRejected(
        reason: validationFailure,
      );
    }
    try {
      contribution.activate();
    } catch (_) {
      return const WorkbenchContributionRegistrationRejected(
        reason: 'activation-failed',
      );
    }

    late final WorkbenchContributionRegistration handle;
    final _RegisteredWorkbenchContribution registration =
        _RegisteredWorkbenchContribution(
          contribution: contribution,
          registrationOrder: _nextRegistrationOrder,
          handleFactory: (WorkbenchContributionLifecycleCallback dispose) {
            handle = WorkbenchContributionRegistration._(
              contribution: contribution,
              disposeCallback: dispose,
            );
            return handle;
          },
        );
    _nextRegistrationOrder += 1;
    _registrations.add(registration);
    return WorkbenchContributionRegistrationAccepted(registration: handle);
  }

  /// Disposes every active contribution registration.
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    final List<WorkbenchContributionRegistration> handles = _registrations
        .map((_RegisteredWorkbenchContribution registration) {
          return registration.handle;
        })
        .toList(growable: false);
    for (final WorkbenchContributionRegistration handle in handles) {
      handle.dispose();
    }
  }

  String? _validateContribution(WorkbenchContribution contribution) {
    final WorkbenchContributionDescriptor descriptor = contribution.descriptor;
    if (!_isStableIdentifier(descriptor.id)) {
      return 'invalid-contribution-id';
    }
    if (descriptor.title.trim().isEmpty) {
      return 'empty-title';
    }
    if (_registrations.any((_RegisteredWorkbenchContribution registration) {
      return !registration.handle.isDisposed &&
          registration.contribution.descriptor.id == descriptor.id;
    })) {
      return 'duplicate-contribution-id';
    }
    if (descriptor case final WorkbenchCommandContributionDescriptor command) {
      if (!_isStableIdentifier(command.commandId)) {
        return 'invalid-command-id';
      }
    }
    if (descriptor case final WorkbenchToolbarContributionDescriptor toolbar) {
      if (!_isStableIdentifier(toolbar.commandId)) {
        return 'invalid-toolbar-command-id';
      }
    }
    return null;
  }
}

class _RegisteredWorkbenchContribution {
  _RegisteredWorkbenchContribution({
    required this.contribution,
    required this.registrationOrder,
    required WorkbenchContributionRegistration Function(
      WorkbenchContributionLifecycleCallback dispose,
    )
    handleFactory,
  }) : handle = handleFactory(() {
         contribution.deactivate();
       });

  final WorkbenchContribution contribution;
  final int registrationOrder;
  final WorkbenchContributionRegistration handle;
}

int _compareRegistrations(
  _RegisteredWorkbenchContribution left,
  _RegisteredWorkbenchContribution right,
) {
  final int orderComparison = left.contribution.descriptor.order.compareTo(
    right.contribution.descriptor.order,
  );
  if (orderComparison != 0) {
    return orderComparison;
  }
  return left.registrationOrder.compareTo(right.registrationOrder);
}

bool _isStableIdentifier(String value) {
  return _stableIdentifierPattern.hasMatch(value);
}

void _noopLifecycleCallback() {}
