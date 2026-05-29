import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_component.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_filter.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Debug logger used for development-time runtime tracing.
typedef InkEditorDebugLogger =
    void Function({
      required String loggerName,
      required Level level,
      required String message,
    });

/// Disposable runtime subscription returned from managed component registration.
abstract interface class InkEditorEventSubscription {
  /// Releases the registration from the runtime.
  void dispose();
}

/// Observer-only runtime surface exposed outside the controller core.
abstract interface class EditorObserverRuntime {
  /// Runtime-owned stream of raw trace diagnostics.
  Stream<InkEditorRealtimeEvent> get rawTraces;

  /// Runtime-owned stream of internal hot-path signals.
  Stream<InkEditorInternalSignal> get internalSignals;

  /// Runtime-owned stream of public domain events.
  Stream<InkEditorPublicEvent> get publicEvents;

  /// Registers one managed runtime observer component.
  InkEditorEventSubscription registerComponent({
    required InkEditorEventComponent component,
    InkEditorEventFilter filter = const InkEditorEventFilter(),
    int priority = 0,
  });

  /// Disposes runtime-owned resources for the session.
  void dispose();
}

/// Central event runtime for one editor session.
abstract interface class InkEditorEventRuntime
    implements EditorObserverRuntime {
  /// Dispatches one grouped frame produced by the editor core.
  void dispatchFrame(InkEditorEventDispatchFrame frame);
}

/// Centralized runtime log configuration for one editor session.
class InkEditorEventLogPolicy {
  /// Creates the log policy used by the runtime.
  const InkEditorEventLogPolicy({
    this.debugLogger = _developerLog,
    this.debugLoggingEnabled = kDebugMode,
    this.minimumLogLevel = Level.ALL,
    this.includeVerboseEventMetadata = false,
  });

  /// Concrete sink used to emit log records.
  final InkEditorDebugLogger debugLogger;

  /// Whether debug logging is enabled.
  final bool debugLoggingEnabled;

  /// Lowest log level that should be emitted.
  final Level minimumLogLevel;

  /// Whether default logs should include stable event metadata.
  final bool includeVerboseEventMetadata;

  /// Returns the default log level for a raw-channel realtime event.
  Level rawTraceLevel(InkEditorRealtimeEvent trace) {
    return Level.FINER;
  }

  /// Returns the default log level for an internal signal.
  Level internalSignalLevel(InkEditorInternalSignal signal) {
    return Level.FINE;
  }

  /// Returns the default log level for a public event.
  Level publicEventLevel(InkEditorPublicEvent event) {
    switch (event.eventScope) {
      case InkEditorEventScope.document:
        return Level.INFO;
      case InkEditorEventScope.session:
        return Level.CONFIG;
    }
  }

  /// Returns the log level used for runtime diagnostics.
  Level diagnosticLevel() {
    return Level.WARNING;
  }
}

/// Default in-process runtime used by the editor session.
class StreamInkEditorEventRuntime implements InkEditorEventRuntime {
  /// Creates the default runtime-backed event manager.
  StreamInkEditorEventRuntime({
    InkEditorEventLogPolicy logPolicy = const InkEditorEventLogPolicy(),
  }) : _rawTracesController =
           StreamController<InkEditorRealtimeEvent>.broadcast(sync: true),
       _internalSignalsController =
           StreamController<InkEditorInternalSignal>.broadcast(sync: true),
       _publicEventsController =
           StreamController<InkEditorPublicEvent>.broadcast(sync: false),
       _logPolicy = logPolicy;

  final StreamController<InkEditorRealtimeEvent> _rawTracesController;
  final StreamController<InkEditorInternalSignal> _internalSignalsController;
  final StreamController<InkEditorPublicEvent> _publicEventsController;
  final InkEditorEventLogPolicy _logPolicy;
  final List<_RuntimeComponentRegistration> _registrations =
      <_RuntimeComponentRegistration>[];

  bool _isDisposed = false;
  int _nextRegistrationOrder = 0;

  @override
  Stream<InkEditorRealtimeEvent> get rawTraces {
    return _rawTracesController.stream;
  }

  @override
  Stream<InkEditorInternalSignal> get internalSignals {
    return _internalSignalsController.stream;
  }

  @override
  Stream<InkEditorPublicEvent> get publicEvents {
    return _publicEventsController.stream;
  }

  @override
  InkEditorEventSubscription registerComponent({
    required InkEditorEventComponent component,
    InkEditorEventFilter filter = const InkEditorEventFilter(),
    int priority = 0,
  }) {
    if (_isDisposed) {
      _logDebugMessage(
        loggerName: 'InkEditor.runtime',
        level: _logPolicy.diagnosticLevel(),
        message:
            'component-registration-rejected action=register '
            'component=${component.runtimeType} reason=disposed',
      );
      return _RuntimeComponentSubscription.noop();
    }
    final _RuntimeComponentRegistration registration =
        _RuntimeComponentRegistration(
          component: component,
          filter: filter,
          priority: priority,
          order: _nextRegistrationOrder,
        );
    _nextRegistrationOrder += 1;
    final bool attached = _invokeComponentCallback(
      component: component,
      actionName: 'attach',
      callback: component.attach,
    );
    if (!attached) {
      _rollbackFailedRegistration(component: component, attached: false);
      return _RuntimeComponentSubscription.noop();
    }
    final bool activated = _invokeComponentCallback(
      component: component,
      actionName: 'activate',
      callback: component.activate,
    );
    if (!activated) {
      _rollbackFailedRegistration(component: component, attached: true);
      return _RuntimeComponentSubscription.noop();
    }
    _registrations.add(registration);
    return _RuntimeComponentSubscription(
      disposeCallback: () {
        _disposeRegistration(registration);
      },
    );
  }

  /// Rolls back a failed registration attempt without keeping a live entry.
  void _rollbackFailedRegistration({
    required InkEditorEventComponent component,
    required bool attached,
  }) {
    if (attached) {
      _invokeComponentCallback(
        component: component,
        actionName: 'deactivate',
        callback: component.deactivate,
      );
    }
    _invokeComponentCallback(
      component: component,
      actionName: 'detach',
      callback: component.detach,
    );
  }

  @override
  void dispatchFrame(InkEditorEventDispatchFrame frame) {
    if (_isDisposed || frame.isEmpty) {
      return;
    }
    final List<_RuntimeComponentRegistration> orderedRegistrations =
        _sortedRegistrations();
    final List<_RuntimeComponentRegistration> lifecycleRegistrations =
        frame.requiresLifecycleCallbacks
        ? orderedRegistrations
              .where(
                (_RuntimeComponentRegistration registration) =>
                    _frameMatchesFilter(
                      frame: frame,
                      filter: registration.filter,
                    ),
              )
              .toList(growable: false)
        : const <_RuntimeComponentRegistration>[];

    if (frame.requiresLifecycleCallbacks) {
      for (final _RuntimeComponentRegistration registration
          in lifecycleRegistrations) {
        if (registration.isDisposed) {
          continue;
        }
        _invokeComponentCallback(
          component: registration.component,
          actionName: 'beforeDispatch',
          callback: () {
            registration.component.beforeDispatch(frame);
          },
        );
      }
    }

    for (final InkEditorRealtimeEvent trace in frame.rawTraces) {
      _logDebugMessage(
        loggerName: 'InkEditor.raw',
        level: _logPolicy.rawTraceLevel(trace),
        message: _formatRawTrace(trace),
      );
      _safeAddToStreamController<InkEditorRealtimeEvent>(
        controller: _rawTracesController,
        event: trace,
      );
      for (final _RuntimeComponentRegistration registration
          in orderedRegistrations) {
        if (registration.isDisposed) {
          continue;
        }
        if (!registration.filter.matchesRawTrace(trace)) {
          continue;
        }
        _invokeComponentCallback(
          component: registration.component,
          actionName: 'onRawTrace',
          callback: () {
            registration.component.onRawTrace(trace);
          },
        );
      }
    }

    for (final InkEditorInternalSignal signal in frame.internalSignals) {
      _logDebugMessage(
        loggerName: 'InkEditor.internal',
        level: _logPolicy.internalSignalLevel(signal),
        message: _formatInternalSignal(signal),
      );
      _safeAddToStreamController<InkEditorInternalSignal>(
        controller: _internalSignalsController,
        event: signal,
      );
      for (final _RuntimeComponentRegistration registration
          in orderedRegistrations) {
        if (registration.isDisposed) {
          continue;
        }
        if (!registration.filter.matchesInternalSignal(signal)) {
          continue;
        }
        _invokeComponentCallback(
          component: registration.component,
          actionName: 'onInternalSignal',
          callback: () {
            registration.component.onInternalSignal(signal);
          },
        );
      }
    }

    for (final InkEditorPublicEvent event in frame.publicEvents) {
      _logDebugMessage(
        loggerName: 'InkEditor.public',
        level: _logPolicy.publicEventLevel(event),
        message: _formatPublicEvent(event),
      );
      _safeAddToStreamController<InkEditorPublicEvent>(
        controller: _publicEventsController,
        event: event,
      );
      for (final _RuntimeComponentRegistration registration
          in orderedRegistrations) {
        if (registration.isDisposed) {
          continue;
        }
        if (!registration.filter.matchesPublicEvent(event)) {
          continue;
        }
        _invokeComponentCallback(
          component: registration.component,
          actionName: 'onPublicEvent',
          callback: () {
            registration.component.onPublicEvent(event);
          },
        );
      }
    }

    if (frame.requiresLifecycleCallbacks) {
      for (final _RuntimeComponentRegistration registration
          in lifecycleRegistrations) {
        if (registration.isDisposed) {
          continue;
        }
        _invokeComponentCallback(
          component: registration.component,
          actionName: 'afterDispatch',
          callback: () {
            registration.component.afterDispatch(frame);
          },
        );
      }
    }
  }

  @override
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    final List<_RuntimeComponentRegistration> registrations =
        List<_RuntimeComponentRegistration>.from(_registrations);
    for (final _RuntimeComponentRegistration registration in registrations) {
      _disposeRegistration(registration);
    }
    _rawTracesController.close();
    _internalSignalsController.close();
    _publicEventsController.close();
  }

  void _disposeRegistration(_RuntimeComponentRegistration registration) {
    if (registration.isDisposed) {
      return;
    }
    registration.isDisposed = true;
    _registrations.remove(registration);
    _invokeComponentCallback(
      component: registration.component,
      actionName: 'deactivate',
      callback: registration.component.deactivate,
    );
    _invokeComponentCallback(
      component: registration.component,
      actionName: 'detach',
      callback: registration.component.detach,
    );
  }

  List<_RuntimeComponentRegistration> _sortedRegistrations() {
    final List<_RuntimeComponentRegistration> registrations = _registrations
        .where(
          (_RuntimeComponentRegistration registration) =>
              !registration.isDisposed,
        )
        .toList(growable: false);
    registrations.sort(_compareRegistrations);
    return registrations;
  }

  int _compareRegistrations(
    _RuntimeComponentRegistration left,
    _RuntimeComponentRegistration right,
  ) {
    final int priorityComparison = right.priority.compareTo(left.priority);
    if (priorityComparison != 0) {
      return priorityComparison;
    }
    return left.order.compareTo(right.order);
  }

  bool _frameMatchesFilter({
    required InkEditorEventDispatchFrame frame,
    required InkEditorEventFilter filter,
  }) {
    if (frame.internalSignals.any(filter.matchesInternalSignal)) {
      return true;
    }
    if (frame.publicEvents.any(filter.matchesPublicEvent)) {
      return true;
    }
    return false;
  }

  void _safeAddToStreamController<T>({
    required StreamController<T> controller,
    required T event,
  }) {
    try {
      controller.add(event);
    } catch (error, stackTrace) {
      _logDebugMessage(
        loggerName: 'InkEditor.runtime',
        level: _logPolicy.diagnosticLevel(),
        message:
            'stream-delivery-failed channel=$T error=$error '
            'stackTrace=${_summarizeStackTrace(stackTrace)}',
      );
    }
  }

  bool _invokeComponentCallback({
    required InkEditorEventComponent component,
    required String actionName,
    required void Function() callback,
  }) {
    try {
      callback();
      return true;
    } catch (error, stackTrace) {
      _logDebugMessage(
        loggerName: 'InkEditor.runtime',
        level: _logPolicy.diagnosticLevel(),
        message:
            'component-callback-failed action=$actionName '
            'component=${component.runtimeType} error=$error '
            'stackTrace=${_summarizeStackTrace(stackTrace)}',
      );
      return false;
    }
  }

  void _logDebugMessage({
    required String loggerName,
    required Level level,
    required String message,
  }) {
    if (!_logPolicy.debugLoggingEnabled ||
        level.value < _logPolicy.minimumLogLevel.value) {
      return;
    }
    try {
      _logPolicy.debugLogger(
        loggerName: loggerName,
        level: level,
        message: message,
      );
    } catch (_) {
      // Debug logging must never break runtime dispatch.
    }
  }

  String _formatRawTrace(InkEditorRealtimeEvent trace) {
    switch (trace) {
      case InkEditorPenRealtimeEvent():
        return 'kind=${trace.kind.name} '
            'phase=${trace.phase.name} '
            'pointer=${trace.pointerId} '
            'sample=${trace.sampleIndex} '
            'source=${trace.source}';
    }
  }

  String _formatInternalSignal(InkEditorInternalSignal signal) {
    return 'type=${signal.type.name} '
        'pointer=${signal.pointerId} '
        'activePointCount=${signal.activePointCount}';
  }

  String _formatPublicEvent(InkEditorPublicEvent event) {
    final StringBuffer buffer = StringBuffer(
      'name=${event.eventName} '
      'scope=${event.eventScope.name} '
      'source=${event.source}',
    );
    if (_logPolicy.includeVerboseEventMetadata) {
      buffer.write(' eventId=${event.eventId}');
      buffer.write(' revision=${event.documentRevision}');
      buffer.write(' payloadKeys=${event.payload.keys.join(',')}');
    }
    return buffer.toString();
  }

  /// Builds a short stack-trace preview for runtime diagnostics.
  String _summarizeStackTrace(StackTrace stackTrace) {
    final List<String> lines = stackTrace
        .toString()
        .trim()
        .split('\n')
        .where((String line) => line.trim().isNotEmpty)
        .take(3)
        .toList(growable: false);
    return lines.join(' | ');
  }
}

class _RuntimeComponentRegistration {
  _RuntimeComponentRegistration({
    required this.component,
    required this.filter,
    required this.priority,
    required this.order,
  });

  final InkEditorEventComponent component;
  final InkEditorEventFilter filter;
  final int priority;
  final int order;
  bool isDisposed = false;
}

class _RuntimeComponentSubscription implements InkEditorEventSubscription {
  _RuntimeComponentSubscription({required this.disposeCallback});

  /// Creates an inert subscription returned for rejected registrations.
  _RuntimeComponentSubscription.noop() : disposeCallback = _noopDispose;

  final VoidCallback disposeCallback;
  bool _isDisposed = false;

  @override
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    disposeCallback();
  }
}

/// No-op cleanup used by rejected runtime subscriptions.
void _noopDispose() {}

/// Writes a debug event record through the standard developer log sink.
void _developerLog({
  required String loggerName,
  required Level level,
  required String message,
}) {
  developer.log(message, name: loggerName, level: level.value);
}
