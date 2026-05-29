import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Managed component that participates in one editor event runtime session.
abstract class InkEditorEventComponent {
  /// Called when the runtime registers the component.
  void attach() {}

  /// Called when the component becomes active for the current session.
  void activate() {}

  /// Called before a matching dispatch frame begins delivery.
  void beforeDispatch(InkEditorEventDispatchFrame frame) {}

  /// Called for each matching raw-channel realtime event.
  void onRawTrace(InkEditorRealtimeEvent trace) {}

  /// Called for each matching internal signal.
  void onInternalSignal(InkEditorInternalSignal signal) {}

  /// Called for each matching public event.
  void onPublicEvent(InkEditorPublicEvent event) {}

  /// Called after a matching dispatch frame completes delivery.
  void afterDispatch(InkEditorEventDispatchFrame frame) {}

  /// Called when the component is being deactivated.
  void deactivate() {}

  /// Called when the runtime detaches the component.
  void detach() {}
}
