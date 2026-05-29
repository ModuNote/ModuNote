import 'package:flutter/gestures.dart';

/// Classifies a pointer kind against the editor's inking policy.
class InkInputPolicyDecision {
  /// Creates an input policy decision.
  const InkInputPolicyDecision({
    required this.allowsInking,
    required this.eventSource,
    required this.preservesStylusMetrics,
  });

  /// Whether the pointer kind may create committed ink.
  final bool allowsInking;

  /// Public source label used by domain events.
  final String eventSource;

  /// Whether stylus-specific metadata should be persisted.
  final bool preservesStylusMetrics;
}

/// Defines how the editor accepts or rejects pointer kinds.
abstract interface class InkInputPolicy {
  /// Returns the decision for a specific pointer kind.
  InkInputPolicyDecision classify(PointerDeviceKind kind);
}

/// MVP inking policy for ModuNote.
class MvpInkInputPolicy implements InkInputPolicy {
  /// Creates the default MVP inking policy.
  const MvpInkInputPolicy();

  static const InkInputPolicyDecision _stylusDecision = InkInputPolicyDecision(
    allowsInking: true,
    eventSource: 'stylus',
    preservesStylusMetrics: true,
  );

  static const InkInputPolicyDecision _desktopDecision = InkInputPolicyDecision(
    allowsInking: true,
    eventSource: 'desktop-pointer',
    preservesStylusMetrics: false,
  );

  static const InkInputPolicyDecision _unsupportedDecision =
      InkInputPolicyDecision(
        allowsInking: false,
        eventSource: 'unsupported',
        preservesStylusMetrics: false,
      );

  @override
  InkInputPolicyDecision classify(PointerDeviceKind kind) {
    switch (kind) {
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
        return _stylusDecision;
      case PointerDeviceKind.mouse:
      case PointerDeviceKind.trackpad:
        return _desktopDecision;
      case PointerDeviceKind.touch:
      case PointerDeviceKind.unknown:
        return _unsupportedDecision;
    }
  }
}
