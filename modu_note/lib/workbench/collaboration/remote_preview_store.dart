import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// Session-local store for remote unreliable preview samples.
class RemotePreviewStore {
  /// Creates a remote preview store.
  RemotePreviewStore({this.finalizedRetention = const Duration(seconds: 20)});

  /// Retention window used to ignore late unreliable packets after finalization.
  final Duration finalizedRetention;

  final Map<String, CollaborationPreviewSample> _latestSamples =
      <String, CollaborationPreviewSample>{};
  final Map<String, DateTime> _lastUpdatedAt = <String, DateTime>{};
  final Map<String, DateTime> _finalizedAt = <String, DateTime>{};

  /// Active preview samples keyed by interaction identifier.
  Map<String, CollaborationPreviewSample> get latestSamples {
    return Map<String, CollaborationPreviewSample>.unmodifiable(_latestSamples);
  }

  /// Applies a remote preview sample unless its interaction already finalized.
  bool applyPreview(CollaborationPreviewSample sample, DateTime now) {
    pruneFinalized(now);
    if (_finalizedAt.containsKey(sample.interactionId)) {
      return false;
    }
    final CollaborationPreviewSample? previous =
        _latestSamples[sample.interactionId];
    if (previous != null && previous.seq > sample.seq) {
      return false;
    }
    _latestSamples[sample.interactionId] = sample;
    _lastUpdatedAt[sample.interactionId] = now;
    return true;
  }

  /// Removes a preview after its durable command has applied successfully.
  bool finalizeInteraction(String interactionId, DateTime now) {
    final bool removed = _latestSamples.remove(interactionId) != null;
    _lastUpdatedAt.remove(interactionId);
    _finalizedAt[interactionId] = now;
    pruneFinalized(now);
    return removed;
  }

  /// Expires previews that have not received samples before the timeout.
  List<String> expireAbandoned(Duration timeout, DateTime now) {
    final List<String> expiredInteractionIds = <String>[];
    for (final MapEntry<String, DateTime> entry
        in _lastUpdatedAt.entries.toList(growable: false)) {
      if (now.difference(entry.value) <= timeout) {
        continue;
      }
      _latestSamples.remove(entry.key);
      _lastUpdatedAt.remove(entry.key);
      expiredInteractionIds.add(entry.key);
    }
    return expiredInteractionIds;
  }

  /// Prunes old finalized markers once late-packet protection is no longer useful.
  void pruneFinalized(DateTime now) {
    for (final MapEntry<String, DateTime> entry in _finalizedAt.entries.toList(
      growable: false,
    )) {
      if (now.difference(entry.value) > finalizedRetention) {
        _finalizedAt.remove(entry.key);
      }
    }
  }
}
