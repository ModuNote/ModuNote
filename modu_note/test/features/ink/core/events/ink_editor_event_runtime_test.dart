import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_component.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_filter.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Captured runtime log entry emitted by the event runtime.
class _RecordedInkEditorLog {
  /// Creates a captured runtime log entry.
  const _RecordedInkEditorLog({
    required this.loggerName,
    required this.level,
    required this.message,
  });

  /// Name assigned to the emitted logger.
  final String loggerName;

  /// Standard logging level assigned to the message.
  final Level level;

  /// Human-readable payload written to the log sink.
  final String message;
}

/// Verifies runtime-managed delivery, logging, and compatibility streams.
void main() {
  test(
    'logs raw traces, internal signals, and public events through one policy',
    () async {
      final List<_RecordedInkEditorLog> recordedLogs =
          <_RecordedInkEditorLog>[];
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime(
        logPolicy: InkEditorEventLogPolicy(
          debugLogger:
              ({
                required String loggerName,
                required Level level,
                required String message,
              }) {
                recordedLogs.add(
                  _RecordedInkEditorLog(
                    loggerName: loggerName,
                    level: level,
                    message: message,
                  ),
                );
              },
          debugLoggingEnabled: true,
        ),
      );
      addTearDown(runtime.dispose);

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          rawTraces: <InkEditorRealtimeEvent>[
            const InkEditorPenRealtimeEvent(
              pointerId: 7,
              phase: InkEditorRealtimeEventPhase.started,
              sampleIndex: 0,
              source: 'stylus',
              x: 120,
              y: 180,
              timeOffset: Duration.zero,
              pressure: 0.8,
              tilt: 0.2,
              orientation: 0.1,
            ),
          ],
          internalSignals: <InkEditorInternalSignal>[
            const InkEditorInternalSignal(
              type: InkEditorInternalSignalType.activeStrokeUpdated,
              pointerId: 7,
              activePointCount: 3,
            ),
          ],
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-1',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-1'},
              occurredAt: DateTime.utc(2026, 3, 12, 10),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
            InkEditorPublicEvent(
              eventId: 'event-2',
              eventName: 'stroke.committed',
              eventVersion: 1,
              eventScope: InkEditorEventScope.document,
              entityIds: <String, String>{'documentId': 'document-1'},
              occurredAt: DateTime.utc(2026, 3, 12, 10, 1),
              source: 'stylus',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(recordedLogs, hasLength(4));
      expect(recordedLogs[0].loggerName, equals('InkEditor.raw'));
      expect(recordedLogs[0].level, equals(Level.FINER));
      expect(recordedLogs[0].message.contains('x='), isFalse);
      expect(recordedLogs[0].message.contains('y='), isFalse);
      expect(recordedLogs[1].loggerName, equals('InkEditor.internal'));
      expect(recordedLogs[1].level, equals(Level.FINE));
      expect(recordedLogs[2].loggerName, equals('InkEditor.public'));
      expect(recordedLogs[2].level, equals(Level.CONFIG));
      expect(recordedLogs[2].message.contains('payload={'), isFalse);
      expect(recordedLogs[3].loggerName, equals('InkEditor.public'));
      expect(recordedLogs[3].level, equals(Level.INFO));
      expect(recordedLogs[3].message.contains('payload={'), isFalse);
    },
  );

  test('keeps raw sync and public async stream compatibility', () async {
    final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
    addTearDown(runtime.dispose);
    final List<String> order = <String>[];

    runtime.rawTraces.listen((InkEditorRealtimeEvent trace) {
      order.add('raw:${trace.phase.name}');
    });
    runtime.publicEvents.listen((InkEditorPublicEvent event) {
      order.add('public:${event.eventName}');
    });

    runtime.dispatchFrame(
      InkEditorEventDispatchFrame(
        rawTraces: <InkEditorRealtimeEvent>[
          const InkEditorPenRealtimeEvent(
            pointerId: 1,
            phase: InkEditorRealtimeEventPhase.sampled,
            sampleIndex: 1,
            source: 'stylus',
            x: 10,
            y: 20,
            timeOffset: Duration(milliseconds: 2),
            pressure: 0.8,
            tilt: 0.0,
            orientation: 0.0,
          ),
        ],
        publicEvents: <InkEditorPublicEvent>[
          InkEditorPublicEvent(
            eventId: 'event-3',
            eventName: 'tool.selected',
            eventVersion: 1,
            eventScope: InkEditorEventScope.session,
            entityIds: <String, String>{'documentId': 'document-3'},
            occurredAt: DateTime.utc(2026, 3, 12, 11),
            source: 'toolbar',
            payload: <String, Object?>{'tool': 'pen'},
          ),
        ],
      ),
    );
    order.add('after-dispatch');

    expect(order, equals(<String>['raw:sampled', 'after-dispatch']));

    await Future<void>.delayed(Duration.zero);

    expect(
      order,
      equals(<String>['raw:sampled', 'after-dispatch', 'public:tool.selected']),
    );
  });

  test('delivers lifecycle callbacks in descending priority order', () {
    final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
    addTearDown(runtime.dispose);
    final _RecordingComponent lowPriority = _RecordingComponent('low');
    final _RecordingComponent highPriority = _RecordingComponent('high');

    runtime.registerComponent(
      component: lowPriority,
      priority: 10,
      filter: const InkEditorEventFilter(includePublicEvents: true),
    );
    runtime.registerComponent(
      component: highPriority,
      priority: 20,
      filter: const InkEditorEventFilter(includePublicEvents: true),
    );

    runtime.dispatchFrame(
      InkEditorEventDispatchFrame(
        publicEvents: <InkEditorPublicEvent>[
          InkEditorPublicEvent(
            eventId: 'event-4',
            eventName: 'stroke.committed',
            eventVersion: 1,
            eventScope: InkEditorEventScope.document,
            entityIds: <String, String>{'documentId': 'document-4'},
            occurredAt: DateTime.utc(2026, 3, 12, 12),
            source: 'stylus',
            payload: <String, Object?>{'tool': 'pen'},
          ),
        ],
      ),
    );

    expect(
      highPriority.calls,
      equals(<String>[
        'high.attach',
        'high.activate',
        'high.beforeDispatch',
        'high.public:stroke.committed',
        'high.afterDispatch',
      ]),
    );
    expect(
      lowPriority.calls,
      equals(<String>[
        'low.attach',
        'low.activate',
        'low.beforeDispatch',
        'low.public:stroke.committed',
        'low.afterDispatch',
      ]),
    );
  });

  test(
    'skips lifecycle hooks for raw-only frames while still delivering raw traces',
    () {
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
      addTearDown(runtime.dispose);
      final _RecordingComponent component = _RecordingComponent('raw');

      runtime.registerComponent(
        component: component,
        filter: const InkEditorEventFilter(
          includeRawTraces: true,
          includePublicEvents: false,
        ),
      );

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          rawTraces: <InkEditorRealtimeEvent>[
            const InkEditorPenRealtimeEvent(
              pointerId: 2,
              phase: InkEditorRealtimeEventPhase.sampled,
              sampleIndex: 1,
              source: 'stylus',
              x: 24,
              y: 48,
              timeOffset: Duration(milliseconds: 2),
              pressure: 0.6,
              tilt: 0.0,
              orientation: 0.0,
            ),
          ],
        ),
      );

      expect(
        component.calls,
        equals(<String>['raw.attach', 'raw.activate', 'raw.raw:sampled']),
      );
    },
  );

  test(
    'isolates component failures and continues dispatch to later listeners',
    () async {
      final List<_RecordedInkEditorLog> recordedLogs =
          <_RecordedInkEditorLog>[];
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime(
        logPolicy: InkEditorEventLogPolicy(
          debugLogger:
              ({
                required String loggerName,
                required Level level,
                required String message,
              }) {
                recordedLogs.add(
                  _RecordedInkEditorLog(
                    loggerName: loggerName,
                    level: level,
                    message: message,
                  ),
                );
              },
          debugLoggingEnabled: true,
        ),
      );
      addTearDown(runtime.dispose);
      final _ThrowingComponent throwingComponent = _ThrowingComponent();
      final _RecordingComponent recordingComponent = _RecordingComponent(
        'safe',
      );

      runtime.registerComponent(
        component: throwingComponent,
        priority: 20,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );
      runtime.registerComponent(
        component: recordingComponent,
        priority: 10,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-5',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-5'},
              occurredAt: DateTime.utc(2026, 3, 12, 13),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        recordingComponent.calls,
        containsAll(<String>[
          'safe.beforeDispatch',
          'safe.public:tool.selected',
          'safe.afterDispatch',
        ]),
      );
      expect(
        recordedLogs.any(
          (_RecordedInkEditorLog log) =>
              log.loggerName == 'InkEditor.runtime' &&
              log.level == Level.WARNING &&
              log.message.contains('component-callback-failed'),
        ),
        isTrue,
      );
    },
  );

  test(
    'rejects registration after disposal without attaching the component',
    () {
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
      final _RecordingComponent component = _RecordingComponent('late');

      runtime.dispose();

      final InkEditorEventSubscription subscription = runtime.registerComponent(
        component: component,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );
      subscription.dispose();
      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-7',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-7'},
              occurredAt: DateTime.utc(2026, 3, 12, 14, 30),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );

      expect(component.calls, isEmpty);
    },
  );

  test(
    'rolls back a failed attach callback before later dispatch runs',
    () async {
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
      addTearDown(runtime.dispose);
      final _LifecycleFailingComponent failingComponent =
          _LifecycleFailingComponent(name: 'attach-fail', failOnAttach: true);
      final _RecordingComponent safeComponent = _RecordingComponent('safe');

      runtime.registerComponent(
        component: failingComponent,
        priority: 20,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );
      runtime.registerComponent(
        component: safeComponent,
        priority: 10,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-8',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-8'},
              occurredAt: DateTime.utc(2026, 3, 12, 15),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        failingComponent.calls,
        equals(<String>['attach-fail.attach', 'attach-fail.detach']),
      );
      expect(
        safeComponent.calls,
        containsAll(<String>[
          'safe.beforeDispatch',
          'safe.public:tool.selected',
          'safe.afterDispatch',
        ]),
      );
    },
  );

  test(
    'rolls back a failed activate callback before later dispatch runs',
    () async {
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
      addTearDown(runtime.dispose);
      final _LifecycleFailingComponent failingComponent =
          _LifecycleFailingComponent(
            name: 'activate-fail',
            failOnActivate: true,
          );
      final _RecordingComponent safeComponent = _RecordingComponent('safe');

      runtime.registerComponent(
        component: failingComponent,
        priority: 20,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );
      runtime.registerComponent(
        component: safeComponent,
        priority: 10,
        filter: const InkEditorEventFilter(includePublicEvents: true),
      );

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-9',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-9'},
              occurredAt: DateTime.utc(2026, 3, 12, 15, 30),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        failingComponent.calls,
        equals(<String>[
          'activate-fail.attach',
          'activate-fail.activate',
          'activate-fail.deactivate',
          'activate-fail.detach',
        ]),
      );
      expect(
        safeComponent.calls,
        containsAll(<String>[
          'safe.beforeDispatch',
          'safe.public:tool.selected',
          'safe.afterDispatch',
        ]),
      );
    },
  );

  test(
    'includes stable event metadata only when verbose logging is enabled',
    () async {
      final List<_RecordedInkEditorLog> recordedLogs =
          <_RecordedInkEditorLog>[];
      final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime(
        logPolicy: InkEditorEventLogPolicy(
          debugLogger:
              ({
                required String loggerName,
                required Level level,
                required String message,
              }) {
                recordedLogs.add(
                  _RecordedInkEditorLog(
                    loggerName: loggerName,
                    level: level,
                    message: message,
                  ),
                );
              },
          debugLoggingEnabled: true,
          includeVerboseEventMetadata: true,
        ),
      );
      addTearDown(runtime.dispose);

      runtime.dispatchFrame(
        InkEditorEventDispatchFrame(
          publicEvents: <InkEditorPublicEvent>[
            InkEditorPublicEvent(
              eventId: 'event-10',
              eventName: 'tool.selected',
              eventVersion: 1,
              eventScope: InkEditorEventScope.session,
              entityIds: <String, String>{'documentId': 'document-10'},
              occurredAt: DateTime.utc(2026, 3, 12, 16),
              source: 'toolbar',
              payload: <String, Object?>{'tool': 'pen'},
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(recordedLogs, hasLength(1));
      expect(recordedLogs.single.message.contains('eventId=event-10'), isTrue);
      expect(recordedLogs.single.message.contains('payloadKeys=tool'), isTrue);
    },
  );

  test('skips later callbacks after a component disposes itself mid-frame', () {
    final StreamInkEditorEventRuntime runtime = StreamInkEditorEventRuntime();
    addTearDown(runtime.dispose);
    final _RecordingComponent trailingComponent = _RecordingComponent(
      'trailing',
    );
    final _SelfDisposingComponent selfDisposingComponent =
        _SelfDisposingComponent();

    selfDisposingComponent.subscription = runtime.registerComponent(
      component: selfDisposingComponent,
      priority: 20,
      filter: const InkEditorEventFilter(includePublicEvents: true),
    );
    runtime.registerComponent(
      component: trailingComponent,
      priority: 10,
      filter: const InkEditorEventFilter(includePublicEvents: true),
    );

    runtime.dispatchFrame(
      InkEditorEventDispatchFrame(
        publicEvents: <InkEditorPublicEvent>[
          InkEditorPublicEvent(
            eventId: 'event-6',
            eventName: 'stroke.committed',
            eventVersion: 1,
            eventScope: InkEditorEventScope.document,
            entityIds: <String, String>{'documentId': 'document-6'},
            occurredAt: DateTime.utc(2026, 3, 12, 14),
            source: 'stylus',
            payload: <String, Object?>{'tool': 'pen'},
          ),
        ],
      ),
    );

    expect(
      selfDisposingComponent.calls,
      equals(<String>[
        'self.attach',
        'self.activate',
        'self.beforeDispatch',
        'self.public:stroke.committed',
      ]),
    );
    expect(
      trailingComponent.calls,
      containsAll(<String>[
        'trailing.beforeDispatch',
        'trailing.public:stroke.committed',
        'trailing.afterDispatch',
      ]),
    );
  });
}

class _RecordingComponent extends InkEditorEventComponent {
  _RecordingComponent(this.name);

  final String name;
  final List<String> calls = <String>[];

  @override
  void attach() {
    calls.add('$name.attach');
  }

  @override
  void activate() {
    calls.add('$name.activate');
  }

  @override
  void beforeDispatch(InkEditorEventDispatchFrame frame) {
    calls.add('$name.beforeDispatch');
  }

  @override
  void onRawTrace(InkEditorRealtimeEvent trace) {
    calls.add('$name.raw:${trace.phase.name}');
  }

  @override
  void onPublicEvent(InkEditorPublicEvent event) {
    calls.add('$name.public:${event.eventName}');
  }

  @override
  void afterDispatch(InkEditorEventDispatchFrame frame) {
    calls.add('$name.afterDispatch');
  }
}

class _ThrowingComponent extends InkEditorEventComponent {
  @override
  void onPublicEvent(InkEditorPublicEvent event) {
    throw StateError('component failed for ${event.eventName}');
  }
}

class _SelfDisposingComponent extends InkEditorEventComponent {
  final List<String> calls = <String>[];
  InkEditorEventSubscription? subscription;

  @override
  void attach() {
    calls.add('self.attach');
  }

  @override
  void activate() {
    calls.add('self.activate');
  }

  @override
  void beforeDispatch(InkEditorEventDispatchFrame frame) {
    calls.add('self.beforeDispatch');
  }

  @override
  void onPublicEvent(InkEditorPublicEvent event) {
    calls.add('self.public:${event.eventName}');
    subscription?.dispose();
  }

  @override
  void afterDispatch(InkEditorEventDispatchFrame frame) {
    calls.add('self.afterDispatch');
  }
}

/// Component that fails during attach or activate to test rollback behavior.
class _LifecycleFailingComponent extends InkEditorEventComponent {
  /// Creates a lifecycle-failing component with a configurable failure point.
  _LifecycleFailingComponent({
    required this.name,
    this.failOnAttach = false,
    this.failOnActivate = false,
  });

  /// Human-readable label used in recorded calls.
  final String name;

  /// Whether `attach` should throw.
  final bool failOnAttach;

  /// Whether `activate` should throw.
  final bool failOnActivate;

  /// Recorded lifecycle calls.
  final List<String> calls = <String>[];

  @override
  void attach() {
    calls.add('$name.attach');
    if (failOnAttach) {
      throw StateError('attach failed');
    }
  }

  @override
  void activate() {
    calls.add('$name.activate');
    if (failOnActivate) {
      throw StateError('activate failed');
    }
  }

  @override
  void deactivate() {
    calls.add('$name.deactivate');
  }

  @override
  void detach() {
    calls.add('$name.detach');
  }
}
