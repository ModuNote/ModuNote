import 'dart:async';

/// Coalesces bursty save requests into serialized latest-value commits.
class CollectionSaveCoalescer<T> {
  /// Creates a save coalescer that calls [commit] for pending values.
  CollectionSaveCoalescer({required Future<void> Function(T value) commit})
    : _commit = commit;

  final Future<void> Function(T value) _commit;
  T? _pendingValue;
  bool _hasPendingValue = false;
  bool _isDraining = false;
  Completer<void>? _drainCompleter;

  /// Queues a value and returns after all currently queued work is drained.
  Future<void> schedule(T value) async {
    _pendingValue = value;
    _hasPendingValue = true;
    if (_isDraining) {
      return _drainCompleter!.future;
    }
    _isDraining = true;
    _drainCompleter = Completer<void>();
    _drainCompleter!.future.catchError((Object _) {});
    try {
      while (_hasPendingValue) {
        final T valueToCommit = _pendingValue as T;
        _pendingValue = null;
        _hasPendingValue = false;
        await _commit(valueToCommit);
      }
      _drainCompleter!.complete();
    } catch (error, stackTrace) {
      _drainCompleter!.completeError(error, stackTrace);
      rethrow;
    } finally {
      _isDraining = false;
      _drainCompleter = null;
    }
  }
}
