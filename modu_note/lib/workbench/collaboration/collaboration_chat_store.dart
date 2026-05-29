import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// Delivery state for a locally or remotely visible chat message.
enum CollaborationChatDeliveryState {
  /// Local message has been submitted but not accepted by the transport yet.
  pending,

  /// Local message was accepted by the local chat lane.
  sentLocally,

  /// Local message failed before the transport accepted it.
  failed,

  /// Remote message accepted into the active chat store.
  received,
}

/// Immutable message entry rendered by collaboration chat UI.
class CollaborationChatEntry {
  /// Creates a chat entry.
  const CollaborationChatEntry({
    required this.messageId,
    required this.roomId,
    required this.senderPeerId,
    required this.senderRole,
    required this.body,
    required this.sentAt,
    required this.isLocal,
    required this.deliveryState,
  });

  /// Stable message identifier.
  final String messageId;

  /// Room identifier for the active collaboration session.
  final String roomId;

  /// Peer identifier that authored the message.
  final String senderPeerId;

  /// Role derived from active collaboration session metadata.
  final CollaborationPeerRole senderRole;

  /// Plain text message body.
  final String body;

  /// Sender timestamp carried by the chat envelope.
  final DateTime sentAt;

  /// Whether this message was authored by the local peer.
  final bool isLocal;

  /// Current local delivery state.
  final CollaborationChatDeliveryState deliveryState;

  /// Returns a copy with selected fields replaced.
  CollaborationChatEntry copyWith({
    CollaborationChatDeliveryState? deliveryState,
  }) {
    return CollaborationChatEntry(
      messageId: messageId,
      roomId: roomId,
      senderPeerId: senderPeerId,
      senderRole: senderRole,
      body: body,
      sentAt: sentAt,
      isLocal: isLocal,
      deliveryState: deliveryState ?? this.deliveryState,
    );
  }
}

/// Session-local store for collaboration chat messages and affordance state.
class CollaborationChatStore extends ChangeNotifier {
  /// Creates a chat store.
  CollaborationChatStore({this.typingTimeout = const Duration(seconds: 4)});

  /// Time after which remote typing state is cleared.
  final Duration typingTimeout;

  final List<CollaborationChatEntry> _messages = <CollaborationChatEntry>[];
  final Set<String> _acceptedMessageIds = <String>{};
  Timer? _typingTimer;
  bool _remoteTyping = false;
  int _unreadCount = 0;

  /// Visible messages in accepted receive order.
  List<CollaborationChatEntry> get messages {
    return List<CollaborationChatEntry>.unmodifiable(_messages);
  }

  /// Number of remote messages not yet marked visible by the Chat view.
  int get unreadCount {
    return _unreadCount;
  }

  /// Whether the known remote peer is currently typing.
  bool get remoteTyping {
    return _remoteTyping;
  }

  /// Adds a local pending message if its identifier is new.
  void addPendingLocal(CollaborationChatEntry entry) {
    if (!_acceptedMessageIds.add(entry.messageId)) {
      return;
    }
    _messages.add(entry);
    notifyListeners();
  }

  /// Accepts a remote message and returns whether it was newly visible.
  bool acceptRemote(CollaborationChatEntry entry, {required bool visible}) {
    if (!_acceptedMessageIds.add(entry.messageId)) {
      return false;
    }
    _messages.add(entry);
    _clearTypingTimer();
    _remoteTyping = false;
    if (!visible) {
      _unreadCount += 1;
    }
    notifyListeners();
    return true;
  }

  /// Marks a local message as accepted by the local chat lane.
  void markSentLocally(String messageId) {
    _replaceMessage(messageId, CollaborationChatDeliveryState.sentLocally);
  }

  /// Marks a local message as failed.
  void markFailed(String messageId) {
    _replaceMessage(messageId, CollaborationChatDeliveryState.failed);
  }

  /// Marks a failed local message as pending for retry.
  void markRetrying(String messageId) {
    _replaceMessage(messageId, CollaborationChatDeliveryState.pending);
  }

  /// Clears unread state for currently visible chat messages.
  void markAllRead() {
    if (_unreadCount == 0) {
      return;
    }
    _unreadCount = 0;
    notifyListeners();
  }

  /// Updates remote typing state and schedules timeout cleanup.
  void setRemoteTyping(bool isTyping) {
    _clearTypingTimer();
    _remoteTyping = isTyping;
    if (isTyping) {
      _typingTimer = Timer(typingTimeout, () {
        _remoteTyping = false;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// Clears all session-local chat state.
  void clear() {
    _messages.clear();
    _acceptedMessageIds.clear();
    _unreadCount = 0;
    _remoteTyping = false;
    _clearTypingTimer();
    notifyListeners();
  }

  /// Releases timer resources owned by the store.
  @override
  void dispose() {
    _clearTypingTimer();
    super.dispose();
  }

  void _replaceMessage(
    String messageId,
    CollaborationChatDeliveryState deliveryState,
  ) {
    final int index = _messages.indexWhere(
      (CollaborationChatEntry entry) => entry.messageId == messageId,
    );
    if (index < 0) {
      return;
    }
    _messages[index] = _messages[index].copyWith(deliveryState: deliveryState);
    notifyListeners();
  }

  void _clearTypingTimer() {
    _typingTimer?.cancel();
    _typingTimer = null;
  }
}
