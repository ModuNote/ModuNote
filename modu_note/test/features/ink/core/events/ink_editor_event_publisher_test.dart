import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_publisher.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:logging/logging.dart';

/// Captured debug log entry emitted by the stream-backed event publisher.
class _RecordedInkEditorLog {
  /// Creates a captured debug log entry.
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

/// Verifies debug-console tracing behavior for the stream-backed event publisher.
void main() {
  test(
    'logs raw traces, internal signals, and public events with separated levels',
    () {
      final List<_RecordedInkEditorLog> recordedLogs =
          <_RecordedInkEditorLog>[];
      final StreamInkEditorEventPublisher publisher =
          StreamInkEditorEventPublisher(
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
          );
      addTearDown(publisher.dispose);

      publisher.publishRawTrace(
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
      );
      publisher.publishInternalSignal(
        const InkEditorInternalSignal(
          type: InkEditorInternalSignalType.activeStrokeUpdated,
          pointerId: 7,
          activePointCount: 3,
        ),
      );
      publisher.publishPublicEvent(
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
      );
      publisher.publishPublicEvent(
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
      );

      expect(recordedLogs, hasLength(4));
      expect(recordedLogs[0].loggerName, equals('InkEditor.raw'));
      expect(recordedLogs[0].level, equals(Level.FINER));
      expect(recordedLogs[0].message, contains('pointer=7'));
      expect(recordedLogs[1].loggerName, equals('InkEditor.internal'));
      expect(recordedLogs[1].level, equals(Level.FINE));
      expect(recordedLogs[1].message, contains('activePointCount=3'));
      expect(recordedLogs[2].loggerName, equals('InkEditor.public'));
      expect(recordedLogs[2].level, equals(Level.CONFIG));
      expect(recordedLogs[2].message, contains('name=tool.selected'));
      expect(recordedLogs[3].loggerName, equals('InkEditor.public'));
      expect(recordedLogs[3].level, equals(Level.INFO));
      expect(recordedLogs[3].message, contains('name=stroke.committed'));
    },
  );

  test('does not log when debug tracing is disabled', () {
    final List<_RecordedInkEditorLog> recordedLogs = <_RecordedInkEditorLog>[];
    final StreamInkEditorEventPublisher publisher =
        StreamInkEditorEventPublisher(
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
          debugLoggingEnabled: false,
        );
    addTearDown(publisher.dispose);

    publisher.publishPublicEvent(
      InkEditorPublicEvent(
        eventId: 'event-2',
        eventName: 'tool.selected',
        eventVersion: 1,
        eventScope: InkEditorEventScope.session,
        entityIds: <String, String>{'documentId': 'document-2'},
        occurredAt: DateTime.utc(2026, 3, 12, 11),
        source: 'toolbar',
        payload: <String, Object?>{'tool': 'highlighter'},
      ),
    );

    expect(recordedLogs, isEmpty);
  });

  test('filters lower-priority logs below the configured minimum level', () {
    final List<_RecordedInkEditorLog> recordedLogs = <_RecordedInkEditorLog>[];
    final StreamInkEditorEventPublisher publisher =
        StreamInkEditorEventPublisher(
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
          minimumLogLevel: Level.INFO,
        );
    addTearDown(publisher.dispose);

    publisher.publishRawTrace(
      const InkEditorPenRealtimeEvent(
        pointerId: 9,
        phase: InkEditorRealtimeEventPhase.sampled,
        sampleIndex: 1,
        source: 'stylus',
        x: 42,
        y: 84,
        timeOffset: Duration(milliseconds: 2),
        pressure: 0.7,
        tilt: 0.0,
        orientation: 0.0,
      ),
    );
    publisher.publishInternalSignal(
      const InkEditorInternalSignal(
        type: InkEditorInternalSignalType.activeStrokeUpdated,
        pointerId: 9,
        activePointCount: 2,
      ),
    );
    publisher.publishPublicEvent(
      InkEditorPublicEvent(
        eventId: 'event-3',
        eventName: 'stroke.erased',
        eventVersion: 1,
        eventScope: InkEditorEventScope.document,
        entityIds: <String, String>{'documentId': 'document-3'},
        occurredAt: DateTime.utc(2026, 3, 12, 12),
        source: 'eraser',
        payload: <String, Object?>{'eraseMode': 'stroke'},
      ),
    );

    expect(recordedLogs, hasLength(1));
    expect(recordedLogs.single.level, equals(Level.INFO));
    expect(recordedLogs.single.message, contains('name=stroke.erased'));
  });
}
