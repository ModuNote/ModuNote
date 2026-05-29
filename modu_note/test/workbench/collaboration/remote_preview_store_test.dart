import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/remote_preview_store.dart';

void main() {
  group('RemotePreviewStore', () {
    test('removes finalized previews and ignores late unreliable samples', () {
      final RemotePreviewStore store = RemotePreviewStore();
      final DateTime now = DateTime.utc(2026, 5, 21, 12);
      final CollaborationPreviewSample sample = _sample(
        interactionId: 'interaction-1',
        seq: 1,
        sentAt: now,
      );

      expect(store.applyPreview(sample, now), isTrue);
      expect(store.latestSamples, contains('interaction-1'));

      expect(store.finalizeInteraction('interaction-1', now), isTrue);
      expect(store.latestSamples, isNot(contains('interaction-1')));

      expect(
        store.applyPreview(
          _sample(
            interactionId: 'interaction-1',
            seq: 2,
            sentAt: now.add(const Duration(milliseconds: 20)),
          ),
          now.add(const Duration(milliseconds: 20)),
        ),
        isFalse,
      );
      expect(store.latestSamples, isEmpty);
    });

    test('expires abandoned previews without creating durable data', () {
      final RemotePreviewStore store = RemotePreviewStore();
      final DateTime now = DateTime.utc(2026, 5, 21, 12);

      store.applyPreview(
        _sample(interactionId: 'interaction-1', seq: 1, sentAt: now),
        now,
      );

      final List<String> expired = store.expireAbandoned(
        const Duration(seconds: 5),
        now.add(const Duration(seconds: 6)),
      );

      expect(expired, <String>['interaction-1']);
      expect(store.latestSamples, isEmpty);
    });
  });
}

CollaborationPreviewSample _sample({
  required String interactionId,
  required int seq,
  required DateTime sentAt,
}) {
  return CollaborationPreviewSample(
    messageId: 'preview-$seq',
    interactionId: interactionId,
    seq: seq,
    documentId: 'doc-1',
    pageId: 'page-1',
    x: (10 + seq).toDouble(),
    y: (20 + seq).toDouble(),
    sentAt: sentAt,
  );
}
