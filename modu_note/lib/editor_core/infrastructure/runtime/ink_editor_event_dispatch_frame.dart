import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Runtime-owned dispatch frame emitted from one editor action boundary.
class InkEditorEventDispatchFrame {
  /// Creates a dispatch frame containing grouped channel outputs.
  InkEditorEventDispatchFrame({
    List<InkEditorRealtimeEvent> rawTraces = const <InkEditorRealtimeEvent>[],
    List<InkEditorInternalSignal> internalSignals =
        const <InkEditorInternalSignal>[],
    List<InkEditorPublicEvent> publicEvents = const <InkEditorPublicEvent>[],
  }) : rawTraces = List<InkEditorRealtimeEvent>.unmodifiable(rawTraces),
       internalSignals = List<InkEditorInternalSignal>.unmodifiable(
         internalSignals,
       ),
       publicEvents = List<InkEditorPublicEvent>.unmodifiable(publicEvents);

  /// Raw trace diagnostics grouped into the frame.
  final List<InkEditorRealtimeEvent> rawTraces;

  /// Internal hot-path signals grouped into the frame.
  final List<InkEditorInternalSignal> internalSignals;

  /// Public domain events grouped into the frame.
  final List<InkEditorPublicEvent> publicEvents;

  /// Whether the frame contains no channel outputs.
  bool get isEmpty {
    return rawTraces.isEmpty && internalSignals.isEmpty && publicEvents.isEmpty;
  }

  /// Whether the frame only contains raw trace diagnostics.
  bool get isRawOnly {
    return rawTraces.isNotEmpty &&
        internalSignals.isEmpty &&
        publicEvents.isEmpty;
  }

  /// Whether the frame contains internal or public outputs that need lifecycle hooks.
  bool get requiresLifecycleCallbacks {
    return internalSignals.isNotEmpty || publicEvents.isNotEmpty;
  }
}
