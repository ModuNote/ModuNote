import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Compatibility publisher seam backed by the central editor event runtime.
abstract interface class InkEditorEventPublisher {
  /// Stream of optional raw-channel realtime diagnostics.
  Stream<InkEditorRealtimeEvent> get rawTraces;

  /// Stream of low-overhead internal hot-path signals.
  Stream<InkEditorInternalSignal> get internalSignals;

  /// Stream of versioned public domain events.
  Stream<InkEditorPublicEvent> get publicEvents;

  /// Publishes an optional raw-channel realtime event.
  void publishRawTrace(InkEditorRealtimeEvent trace);

  /// Publishes a low-overhead internal signal.
  void publishInternalSignal(InkEditorInternalSignal signal);

  /// Publishes a versioned public domain event.
  void publishPublicEvent(InkEditorPublicEvent event);

  /// Disposes resources owned by the publisher.
  void dispose();
}

/// Compatibility wrapper that exposes publisher-style APIs over the runtime.
class StreamInkEditorEventPublisher implements InkEditorEventPublisher {
  /// Creates a publisher backed by a runtime-owned event manager.
  StreamInkEditorEventPublisher({
    InkEditorDebugLogger? debugLogger,
    bool debugLoggingEnabled = kDebugMode,
    Level minimumLogLevel = Level.ALL,
  }) : _runtime = StreamInkEditorEventRuntime(
         logPolicy: InkEditorEventLogPolicy(
           debugLogger: debugLogger ?? _developerLog,
           debugLoggingEnabled: debugLoggingEnabled,
           minimumLogLevel: minimumLogLevel,
         ),
       );

  final InkEditorEventRuntime _runtime;

  @override
  Stream<InkEditorRealtimeEvent> get rawTraces {
    return _runtime.rawTraces;
  }

  @override
  Stream<InkEditorInternalSignal> get internalSignals {
    return _runtime.internalSignals;
  }

  @override
  Stream<InkEditorPublicEvent> get publicEvents {
    return _runtime.publicEvents;
  }

  @override
  void publishRawTrace(InkEditorRealtimeEvent trace) {
    _runtime.dispatchFrame(
      InkEditorEventDispatchFrame(rawTraces: <InkEditorRealtimeEvent>[trace]),
    );
  }

  @override
  void publishInternalSignal(InkEditorInternalSignal signal) {
    _runtime.dispatchFrame(
      InkEditorEventDispatchFrame(
        internalSignals: <InkEditorInternalSignal>[signal],
      ),
    );
  }

  @override
  void publishPublicEvent(InkEditorPublicEvent event) {
    _runtime.dispatchFrame(
      InkEditorEventDispatchFrame(publicEvents: <InkEditorPublicEvent>[event]),
    );
  }

  @override
  void dispose() {
    _runtime.dispose();
  }
}

void _developerLog({
  required String loggerName,
  required Level level,
  required String message,
}) {
  developer.log(message, name: loggerName, level: level.value);
}
