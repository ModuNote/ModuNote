import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Filter that controls which channels and events a component receives.
class InkEditorEventFilter {
  /// Creates a runtime filter for one managed component.
  const InkEditorEventFilter({
    this.includeRawTraces = false,
    this.includeInternalSignals = false,
    this.includePublicEvents = true,
    this.publicEventNames,
    this.publicEventScopes,
  });

  /// Whether raw-channel realtime events should be delivered to the component.
  final bool includeRawTraces;

  /// Whether internal signals should be delivered to the component.
  final bool includeInternalSignals;

  /// Whether public events should be delivered to the component.
  final bool includePublicEvents;

  /// Optional allow-list of public event names.
  final Set<String>? publicEventNames;

  /// Optional allow-list of public event scopes.
  final Set<InkEditorEventScope>? publicEventScopes;

  /// Returns whether the provided raw-channel realtime event should be delivered.
  bool matchesRawTrace(InkEditorRealtimeEvent trace) {
    return includeRawTraces;
  }

  /// Returns whether the provided internal signal should be delivered.
  bool matchesInternalSignal(InkEditorInternalSignal signal) {
    return includeInternalSignals;
  }

  /// Returns whether the provided public event should be delivered.
  bool matchesPublicEvent(InkEditorPublicEvent event) {
    if (!includePublicEvents) {
      return false;
    }
    if (publicEventNames != null &&
        !publicEventNames!.contains(event.eventName)) {
      return false;
    }
    if (publicEventScopes != null &&
        !publicEventScopes!.contains(event.eventScope)) {
      return false;
    }
    return true;
  }
}
