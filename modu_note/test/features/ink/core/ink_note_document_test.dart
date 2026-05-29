import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_pdf_attachment.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';

/// Verifies serializable ink-core model contracts.
void main() {
  test('round-trips the document payload in memory', () {
    final InkNoteDocument document = InkNoteDocument(
      id: 'document-42',
      schemaVersion: 1,
      pages: <InkPage>[
        InkPage(
          id: 'page-1',
          pdfAttachment: const InkPdfAttachment(
            assetId: 'pdf-asset',
            pageNumber: 3,
          ),
          strokes: <InkStroke>[
            InkStroke(
              id: 'stroke-1',
              createdAt: DateTime.utc(2026, 3, 10, 9, 30),
              brushStyle: const InkBrushStyle.pen(),
              points: const <InkStrokePoint>[
                InkStrokePoint(
                  x: 12,
                  y: 24,
                  timeOffset: Duration.zero,
                  pressure: 0.5,
                  tilt: 0.2,
                  orientation: 0.1,
                ),
                InkStrokePoint(
                  x: 32,
                  y: 40,
                  timeOffset: Duration(milliseconds: 12),
                  pressure: 0.7,
                  tilt: 0.25,
                  orientation: 0.15,
                ),
              ],
            ),
          ],
        ),
      ],
      metadata: <String, String>{'title': 'Lecture Notes'},
    );

    final InkNoteDocument restoredDocument = InkNoteDocument.fromJson(
      document.toJson(),
    );

    expect(restoredDocument, equals(document));
  });

  test('round-trips the public event payload in memory', () {
    final InkEditorPublicEvent event = InkEditorPublicEvent(
      eventId: 'event-1',
      eventName: 'stroke.committed',
      eventVersion: 1,
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': 'document-42',
        'pageId': 'page-1',
        'strokeId': 'stroke-1',
      },
      occurredAt: DateTime.utc(2026, 3, 10, 9, 31),
      source: 'stylus',
      documentRevision: 4,
      sequenceInMutation: 0,
      actorId: 'actor-a',
      sessionId: 'session-a',
      causationId: 'cause-a',
      correlationId: 'corr-a',
      payload: <String, Object?>{
        'pointCount': 2,
        'tool': 'pen',
        'brushSnapshot': const InkBrushStyle.pen().toJson(),
      },
    );

    final InkEditorPublicEvent restoredEvent = InkEditorPublicEvent.fromJson(
      event.toJson(),
    );

    expect(restoredEvent, equals(event));
  });
}
