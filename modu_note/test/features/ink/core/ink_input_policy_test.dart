import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/policies/ink_input_policy.dart';

/// Verifies the pointer-kind classification rules used by the ink editor.
void main() {
  const MvpInkInputPolicy policy = MvpInkInputPolicy();

  test('accepts stylus input and preserves stylus metrics', () {
    final InkInputPolicyDecision decision = policy.classify(
      PointerDeviceKind.stylus,
    );

    expect(decision.allowsInking, isTrue);
    expect(decision.eventSource, equals('stylus'));
    expect(decision.preservesStylusMetrics, isTrue);
  });

  test('accepts desktop fallback pointers without stylus metrics', () {
    final InkInputPolicyDecision mouseDecision = policy.classify(
      PointerDeviceKind.mouse,
    );
    final InkInputPolicyDecision trackpadDecision = policy.classify(
      PointerDeviceKind.trackpad,
    );

    expect(mouseDecision.allowsInking, isTrue);
    expect(mouseDecision.eventSource, equals('desktop-pointer'));
    expect(mouseDecision.preservesStylusMetrics, isFalse);
    expect(trackpadDecision, equals(mouseDecision));
  });

  test('rejects unsupported touch-only pointer kinds for the MVP', () {
    final InkInputPolicyDecision touchDecision = policy.classify(
      PointerDeviceKind.touch,
    );
    final InkInputPolicyDecision unknownDecision = policy.classify(
      PointerDeviceKind.unknown,
    );

    expect(touchDecision.allowsInking, isFalse);
    expect(touchDecision.eventSource, equals('unsupported'));
    expect(touchDecision.preservesStylusMetrics, isFalse);
    expect(unknownDecision, equals(touchDecision));
  });
}
