import 'dart:async';

import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';

/// Lightweight summary of an active extension widget session.
class ExtensionWidgetSessionSummary {
  /// Creates an active widget session summary.
  const ExtensionWidgetSessionSummary({
    required this.sessionId,
    required this.extensionId,
    required this.panelId,
    this.isCommandHandlerReady = false,
  });

  /// Session identifier.
  final ExtensionWidgetSessionId sessionId;

  /// Owning extension identifier.
  final String extensionId;

  /// Owning panel contribution identifier.
  final String panelId;

  /// Whether the widget registered a typed host command invocation handler.
  final bool isCommandHandlerReady;
}

/// Identity for one extension widget session.
class ExtensionWidgetSessionId {
  /// Creates a widget session id.
  const ExtensionWidgetSessionId(this.value);

  /// Stable session value.
  final String value;
}

/// Active host-owned session for one extension widget instance.
class ExtensionWidgetSession {
  /// Creates an extension widget session.
  ExtensionWidgetSession({
    required this.sessionId,
    required this.extensionId,
    required this.panelId,
  });

  /// Session identifier.
  final ExtensionWidgetSessionId sessionId;

  /// Owning extension identifier.
  final String extensionId;

  /// Owning panel contribution identifier.
  final String panelId;

  final StreamController<ExtensionBridgeHostMessage> _messages =
      StreamController<ExtensionBridgeHostMessage>.broadcast();
  bool _isDisposed = false;
  bool _isCommandHandlerReady = false;

  /// Host-to-widget messages delivered to this session.
  Stream<ExtensionBridgeHostMessage> get messages {
    return _messages.stream;
  }

  /// Whether this session is disposed.
  bool get isDisposed {
    return _isDisposed;
  }

  /// Lightweight summary of this active widget session.
  ExtensionWidgetSessionSummary get summary {
    return ExtensionWidgetSessionSummary(
      sessionId: sessionId,
      extensionId: extensionId,
      panelId: panelId,
      isCommandHandlerReady: _isCommandHandlerReady,
    );
  }

  /// Marks the widget command invocation handler as registered.
  void markCommandHandlerReady() {
    if (_isDisposed) {
      return;
    }
    _isCommandHandlerReady = true;
  }

  /// Marks the widget command invocation handler as unavailable.
  void markCommandHandlerUnavailable() {
    _isCommandHandlerReady = false;
  }

  /// Delivers a host message to the active widget session.
  bool deliver(ExtensionBridgeHostMessage message) {
    if (_isDisposed) {
      return false;
    }
    _messages.add(message);
    return true;
  }

  /// Disposes the widget session exactly once.
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _isCommandHandlerReady = false;
    await _messages.close();
  }
}

/// Registry of active extension widget sessions.
class ExtensionWidgetSessionRegistry {
  /// Creates a widget session registry.
  ExtensionWidgetSessionRegistry();

  final Map<String, ExtensionWidgetSession> _sessionsByExtensionId =
      <String, ExtensionWidgetSession>{};
  int _nextSessionSequence = 0;

  /// Creates and registers a session for one extension panel.
  ExtensionWidgetSession createSession({
    required String extensionId,
    required String panelId,
  }) {
    final ExtensionWidgetSession? previousSession = _sessionsByExtensionId
        .remove(extensionId);
    if (previousSession != null) {
      unawaited(previousSession.dispose());
    }
    _nextSessionSequence += 1;
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: ExtensionWidgetSessionId(
        '$extensionId.$panelId.$_nextSessionSequence',
      ),
      extensionId: extensionId,
      panelId: panelId,
    );
    _sessionsByExtensionId[extensionId] = session;
    return session;
  }

  /// Returns the active session for an extension.
  ExtensionWidgetSession? sessionForExtension(String extensionId) {
    return _sessionsByExtensionId[extensionId];
  }

  /// Active widget session summaries.
  List<ExtensionWidgetSessionSummary> get sessionSummaries {
    return <ExtensionWidgetSessionSummary>[
      for (final ExtensionWidgetSession session
          in _sessionsByExtensionId.values)
        session.summary,
    ];
  }

  /// Disposes the active session for one extension.
  Future<void> disposeSessionForExtension(String extensionId) async {
    final ExtensionWidgetSession? session = _sessionsByExtensionId.remove(
      extensionId,
    );
    await session?.dispose();
  }

  /// Disposes a session only if it is still the active session.
  Future<void> disposeSessionIfActive(ExtensionWidgetSession session) async {
    final ExtensionWidgetSession? currentSession =
        _sessionsByExtensionId[session.extensionId];
    if (!identical(currentSession, session)) {
      await session.dispose();
      return;
    }
    _sessionsByExtensionId.remove(session.extensionId);
    await session.dispose();
  }

  /// Disposes all sessions owned by this registry.
  Future<void> dispose() async {
    final List<ExtensionWidgetSession> sessions = _sessionsByExtensionId.values
        .toList(growable: false);
    _sessionsByExtensionId.clear();
    for (final ExtensionWidgetSession session in sessions) {
      await session.dispose();
    }
  }
}

/// Dispatches widget-owned extension commands to active widget sessions.
class ExtensionWidgetCommandDispatcher {
  /// Creates a widget command dispatcher.
  const ExtensionWidgetCommandDispatcher({
    required this.sessionRegistry,
    ExtensionWidgetEnablementChecker? isExtensionEnabled,
  }) : _isExtensionEnabled = isExtensionEnabled;

  /// Active session registry.
  final ExtensionWidgetSessionRegistry sessionRegistry;

  final ExtensionWidgetEnablementChecker? _isExtensionEnabled;

  /// Dispatches a command to the owning active widget session.
  ///
  /// This compatibility wrapper returns only whether delivery was accepted.
  /// Prefer [dispatchDetailed] when callers need stable failure reasons.
  bool dispatch({
    required String extensionId,
    required String commandId,
    Map<String, Object?> arguments = const <String, Object?>{},
  }) {
    return dispatchDetailed(
      extensionId: extensionId,
      commandId: commandId,
      arguments: arguments,
    ).isAccepted;
  }

  /// Dispatches a command and returns a structured delivery result.
  ExtensionWidgetCommandDispatchResult dispatchDetailed({
    required String extensionId,
    required String commandId,
    Map<String, Object?> arguments = const <String, Object?>{},
  }) {
    final ExtensionWidgetEnablementChecker? isExtensionEnabled =
        _isExtensionEnabled;
    if (isExtensionEnabled != null && !isExtensionEnabled(extensionId)) {
      return const ExtensionWidgetCommandDispatchResult.rejected(
        reason: 'extension-disabled',
        message: 'Extension is disabled.',
      );
    }
    final ExtensionWidgetSession? session = sessionRegistry.sessionForExtension(
      extensionId,
    );
    if (session == null) {
      return const ExtensionWidgetCommandDispatchResult.rejected(
        reason: 'extension-widget-session-unavailable',
        message: 'No active widget session is available for this extension.',
      );
    }
    final bool delivered = session.deliver(
      ExtensionBridgeHostMessage(
        type: 'command.invoke',
        payload: <String, Object?>{
          'commandId': commandId,
          'arguments': arguments,
        },
      ),
    );
    if (!delivered) {
      return const ExtensionWidgetCommandDispatchResult.rejected(
        reason: 'extension-widget-session-unavailable',
        message: 'The active widget session could not accept the command.',
      );
    }
    return ExtensionWidgetCommandDispatchResult.accepted(
      extensionId: extensionId,
      commandId: commandId,
    );
  }
}

/// Checks whether a widget-owning extension is enabled.
typedef ExtensionWidgetEnablementChecker = bool Function(String extensionId);

/// Result of a widget-owned command delivery attempt.
class ExtensionWidgetCommandDispatchResult {
  /// Creates an accepted widget command dispatch result.
  const ExtensionWidgetCommandDispatchResult.accepted({
    required this.extensionId,
    required this.commandId,
  }) : isAccepted = true,
       reason = null,
       message = null;

  /// Creates a rejected widget command dispatch result.
  const ExtensionWidgetCommandDispatchResult.rejected({
    required this.reason,
    required this.message,
  }) : isAccepted = false,
       extensionId = null,
       commandId = null;

  /// Whether the command was delivered to the widget session.
  final bool isAccepted;

  /// Extension id for an accepted delivery.
  final String? extensionId;

  /// Command id for an accepted delivery.
  final String? commandId;

  /// Stable failure reason for rejected deliveries.
  final String? reason;

  /// Redacted human-readable failure message.
  final String? message;
}
