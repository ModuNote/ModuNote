import 'dart:async';

import 'package:modu_note/workbench/collection/collection_models.dart';

/// User or system source that requested a Collection sync run.
enum CollectionSyncTrigger {
  /// User explicitly requested sync.
  manual,

  /// A repository save marked the Collection dirty.
  repositorySave,

  /// A filesystem watcher observed local changes.
  filesystemEvent,

  /// The app resumed and requested a safety rescan.
  appResumeRescan,
}

/// Provider error category exposed by sync summaries and diagnostics.
enum CollectionSyncErrorCategory {
  /// No provider error occurred.
  none,

  /// User authentication is required before protected work can continue.
  authRequired,

  /// The provider rejected access to the requested files or scope.
  permissionDenied,

  /// A transient network failure interrupted the run.
  network,

  /// The provider asked the client to slow down.
  rateLimit,

  /// The provider or account quota blocked the run.
  quota,

  /// Local and remote content changed concurrently.
  conflict,

  /// A remote item failed validation.
  malformedRemoteItem,

  /// Provider cursors must be rebuilt through initial reconciliation.
  cursorReset,

  /// Unknown recoverable provider failure.
  unknown,
}

/// Operation kind stored in the idempotent sync journal.
enum CollectionSyncOperationKind {
  /// Upload a local file to the provider.
  upload,

  /// Download a remote file into the local Collection.
  download,

  /// Move or rename an existing provider item.
  move,

  /// Delete an existing provider item.
  delete,

  /// Propagate a local tombstone to the provider.
  tombstone,

  /// Create a local or remote conflict copy.
  conflictCopy,
}

/// Status of one idempotent sync journal entry.
enum CollectionSyncOperationStatus {
  /// Operation is waiting to run.
  pending,

  /// Operation completed successfully.
  completed,

  /// Operation failed and can be retried.
  retryableFailure,
}

/// Provider capabilities advertised through the sync registry.
class CollectionSyncProviderCapabilities {
  /// Creates provider capability metadata.
  const CollectionSyncProviderCapabilities({
    required this.supportsUpload,
    required this.supportsDownload,
    required this.supportsMove,
    required this.supportsDelete,
    required this.supportsChangeCursor,
  });

  /// Whether this provider can upload local files.
  final bool supportsUpload;

  /// Whether this provider can download remote files.
  final bool supportsDownload;

  /// Whether this provider can move or rename remote files.
  final bool supportsMove;

  /// Whether this provider can delete remote files.
  final bool supportsDelete;

  /// Whether this provider exposes incremental change cursors.
  final bool supportsChangeCursor;
}

/// Provider registry record used by settings and the coordinator.
class CollectionSyncProviderRecord {
  /// Creates one provider registry record.
  const CollectionSyncProviderRecord({
    required this.providerId,
    required this.displayName,
    required this.capabilities,
  });

  /// Stable provider identifier.
  final String providerId;

  /// User-visible provider name.
  final String displayName;

  /// Provider capabilities.
  final CollectionSyncProviderCapabilities capabilities;
}

/// One remote change reported by a sync provider.
class CollectionRemoteChange {
  /// Creates a remote change DTO.
  const CollectionRemoteChange({
    required this.remoteId,
    required this.relativePath,
    required this.isDeleted,
    this.revision,
    this.mimeType,
    this.byteSize,
  });

  /// Provider-owned remote item identifier.
  final String remoteId;

  /// Collection-relative path proposed by the provider.
  final String relativePath;

  /// Whether this change represents a remote deletion.
  final bool isDeleted;

  /// Optional provider revision marker.
  final String? revision;

  /// Optional remote MIME type.
  final String? mimeType;

  /// Optional remote byte size.
  final int? byteSize;
}

/// Idempotent operation journal entry for resumable sync.
class CollectionSyncOperationJournalEntry {
  /// Creates one operation journal entry.
  const CollectionSyncOperationJournalEntry({
    required this.operationId,
    required this.kind,
    required this.relativePath,
    required this.createdAt,
    this.remoteId,
    this.status = CollectionSyncOperationStatus.pending,
    this.attemptCount = 0,
  });

  /// Stable operation identifier.
  final String operationId;

  /// Operation kind.
  final CollectionSyncOperationKind kind;

  /// Collection-relative path affected by the operation.
  final String relativePath;

  /// Optional provider item identifier.
  final String? remoteId;

  /// Current operation status.
  final CollectionSyncOperationStatus status;

  /// Number of attempts already made.
  final int attemptCount;

  /// Creation timestamp.
  final DateTime createdAt;
}

/// Recoverable conflict record produced by a sync run.
class CollectionSyncConflictRecord {
  /// Creates one sync conflict record.
  const CollectionSyncConflictRecord({
    required this.conflictId,
    required this.noteId,
    required this.localPath,
    required this.remotePath,
    required this.detectedAt,
  });

  /// Stable conflict identifier.
  final String conflictId;

  /// Durable note identifier involved in the conflict.
  final String noteId;

  /// Local Collection-relative path.
  final String localPath;

  /// Remote Collection-relative path.
  final String remotePath;

  /// Detection timestamp.
  final DateTime detectedAt;
}

/// Redacted sync diagnostic safe for UI and logs.
class CollectionSyncDiagnostic {
  /// Creates a redacted sync diagnostic.
  const CollectionSyncDiagnostic({
    required this.id,
    required this.collectionId,
    required this.providerId,
    required this.severity,
    required this.code,
    required this.message,
    required this.timestamp,
    this.relativePath,
    this.errorCategory = CollectionSyncErrorCategory.none,
  });

  /// Diagnostic identifier.
  final String id;

  /// Collection identifier.
  final String collectionId;

  /// Provider identifier.
  final String providerId;

  /// Diagnostic severity.
  final CollectionDiagnosticSeverity severity;

  /// Stable diagnostic code.
  final String code;

  /// Redacted message.
  final String message;

  /// Optional Collection-relative path.
  final String? relativePath;

  /// Provider error category.
  final CollectionSyncErrorCategory errorCategory;

  /// Diagnostic timestamp.
  final DateTime timestamp;
}

/// Request passed to a provider adapter for one sync run.
class CollectionSyncRequest {
  /// Creates a sync request.
  const CollectionSyncRequest({
    required this.collectionId,
    required this.providerId,
    required this.trigger,
    required this.isInitialReconciliation,
  });

  /// Collection being synchronized.
  final String collectionId;

  /// Provider being synchronized.
  final String providerId;

  /// Source that requested this run.
  final CollectionSyncTrigger trigger;

  /// Whether provider mapping state is missing or reset.
  final bool isInitialReconciliation;
}

/// Summary returned by adapters and coordinator runs.
class CollectionSyncRunSummary {
  /// Creates a sync run summary.
  const CollectionSyncRunSummary({
    required this.runId,
    required this.collectionId,
    required this.providerId,
    required this.startedAt,
    required this.finishedAt,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
    this.deletedCount = 0,
    this.conflictCount = 0,
    this.pendingOperationCount = 0,
    this.errorCategory = CollectionSyncErrorCategory.none,
    this.diagnostics = const <CollectionSyncDiagnostic>[],
  });

  /// Sync run identifier.
  final String runId;

  /// Collection identifier.
  final String collectionId;

  /// Provider identifier.
  final String providerId;

  /// Run start timestamp.
  final DateTime startedAt;

  /// Run finish timestamp.
  final DateTime finishedAt;

  /// Number of uploaded items.
  final int uploadedCount;

  /// Number of downloaded items.
  final int downloadedCount;

  /// Number of deleted items.
  final int deletedCount;

  /// Number of conflict records created.
  final int conflictCount;

  /// Number of pending journal operations left after the run.
  final int pendingOperationCount;

  /// Provider error category for this run.
  final CollectionSyncErrorCategory errorCategory;

  /// Redacted diagnostics emitted by this run.
  final List<CollectionSyncDiagnostic> diagnostics;
}

/// Provider-neutral adapter implemented by remote sync backends.
abstract class CollectionSyncAdapter {
  /// Provider registry record.
  CollectionSyncProviderRecord get provider;

  /// Runs one provider sync reconciliation.
  Future<CollectionSyncRunSummary> synchronize(CollectionSyncRequest request);
}

/// Coordinates sync runs per Collection and provider.
class CollectionSyncCoordinator {
  /// Creates a sync coordinator.
  CollectionSyncCoordinator({
    required List<CollectionSyncAdapter> adapters,
    this.automaticTriggerDelay = const Duration(milliseconds: 250),
  }) : _adaptersById = <String, CollectionSyncAdapter>{
         for (final CollectionSyncAdapter adapter in adapters)
           adapter.provider.providerId: adapter,
       };

  /// Debounce delay used for automatic dirty triggers.
  final Duration automaticTriggerDelay;

  final Map<String, CollectionSyncAdapter> _adaptersById;
  final Map<String, _SyncSlot> _slots = <String, _SyncSlot>{};

  /// Requests sync for one Collection/provider pair.
  Future<CollectionSyncRunSummary> requestSync({
    required String collectionId,
    required String providerId,
    required CollectionSyncTrigger trigger,
    bool isInitialReconciliation = false,
  }) {
    final CollectionSyncAdapter adapter = _adapter(providerId);
    final String key = _key(collectionId, providerId);
    final _SyncSlot slot = _slots.putIfAbsent(key, _SyncSlot.new);
    if (trigger != CollectionSyncTrigger.manual &&
        automaticTriggerDelay > Duration.zero &&
        !slot.isRunning) {
      return _scheduleDebouncedRun(
        slot: slot,
        adapter: adapter,
        collectionId: collectionId,
        providerId: providerId,
        trigger: trigger,
        isInitialReconciliation: isInitialReconciliation,
      );
    }
    return _runSingleFlight(
      slot: slot,
      adapter: adapter,
      collectionId: collectionId,
      providerId: providerId,
      trigger: trigger,
      isInitialReconciliation: isInitialReconciliation,
    );
  }

  Future<CollectionSyncRunSummary> _scheduleDebouncedRun({
    required _SyncSlot slot,
    required CollectionSyncAdapter adapter,
    required String collectionId,
    required String providerId,
    required CollectionSyncTrigger trigger,
    required bool isInitialReconciliation,
  }) {
    final Completer<CollectionSyncRunSummary>? existingCompleter =
        slot.debounceCompleter;
    if (existingCompleter != null) {
      return existingCompleter.future;
    }
    final Completer<CollectionSyncRunSummary> completer =
        Completer<CollectionSyncRunSummary>();
    slot.debounceCompleter = completer;
    slot.debounceTimer = Timer(automaticTriggerDelay, () {
      slot.debounceCompleter = null;
      slot.debounceTimer = null;
      _runSingleFlight(
        slot: slot,
        adapter: adapter,
        collectionId: collectionId,
        providerId: providerId,
        trigger: trigger,
        isInitialReconciliation: isInitialReconciliation,
      ).then(completer.complete, onError: completer.completeError);
    });
    return completer.future;
  }

  Future<CollectionSyncRunSummary> _runSingleFlight({
    required _SyncSlot slot,
    required CollectionSyncAdapter adapter,
    required String collectionId,
    required String providerId,
    required CollectionSyncTrigger trigger,
    required bool isInitialReconciliation,
  }) {
    if (slot.isRunning) {
      slot.rerunRequested = true;
      slot.rerunTrigger = trigger;
      return (slot.rerunCompleter ??= Completer<CollectionSyncRunSummary>())
          .future;
    }
    slot.isRunning = true;
    slot.activeCompleter = Completer<CollectionSyncRunSummary>();
    unawaited(
      _drainRuns(
        slot: slot,
        adapter: adapter,
        collectionId: collectionId,
        providerId: providerId,
        trigger: trigger,
        isInitialReconciliation: isInitialReconciliation,
      ),
    );
    return slot.activeCompleter!.future;
  }

  Future<void> _drainRuns({
    required _SyncSlot slot,
    required CollectionSyncAdapter adapter,
    required String collectionId,
    required String providerId,
    required CollectionSyncTrigger trigger,
    required bool isInitialReconciliation,
  }) async {
    try {
      CollectionSyncRunSummary summary = await adapter.synchronize(
        CollectionSyncRequest(
          collectionId: collectionId,
          providerId: providerId,
          trigger: trigger,
          isInitialReconciliation: isInitialReconciliation,
        ),
      );
      slot.activeCompleter?.complete(summary);
      while (slot.rerunRequested) {
        final Completer<CollectionSyncRunSummary>? rerunCompleter =
            slot.rerunCompleter;
        final CollectionSyncTrigger rerunTrigger =
            slot.rerunTrigger ?? CollectionSyncTrigger.repositorySave;
        slot.rerunRequested = false;
        slot.rerunTrigger = null;
        slot.rerunCompleter = null;
        summary = await adapter.synchronize(
          CollectionSyncRequest(
            collectionId: collectionId,
            providerId: providerId,
            trigger: rerunTrigger,
            isInitialReconciliation: isInitialReconciliation,
          ),
        );
        rerunCompleter?.complete(summary);
      }
    } catch (error, stackTrace) {
      slot.activeCompleter?.completeError(error, stackTrace);
      slot.rerunCompleter?.completeError(error, stackTrace);
    } finally {
      slot.isRunning = false;
      slot.activeCompleter = null;
      slot.rerunCompleter = null;
      slot.rerunRequested = false;
      slot.rerunTrigger = null;
    }
  }

  CollectionSyncAdapter _adapter(String providerId) {
    final CollectionSyncAdapter? adapter = _adaptersById[providerId];
    if (adapter == null) {
      throw ArgumentError.value(providerId, 'providerId', 'Unknown provider.');
    }
    return adapter;
  }

  String _key(String collectionId, String providerId) {
    return '$collectionId::$providerId';
  }

  /// Cancels pending automatic debounce timers.
  void dispose() {
    for (final _SyncSlot slot in _slots.values) {
      slot.debounceTimer?.cancel();
    }
    _slots.clear();
  }
}

class _SyncSlot {
  bool isRunning = false;
  bool rerunRequested = false;
  CollectionSyncTrigger? rerunTrigger;
  Completer<CollectionSyncRunSummary>? activeCompleter;
  Completer<CollectionSyncRunSummary>? rerunCompleter;
  Completer<CollectionSyncRunSummary>? debounceCompleter;
  Timer? debounceTimer;
}
