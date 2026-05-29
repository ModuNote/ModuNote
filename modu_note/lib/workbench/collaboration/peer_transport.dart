import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// Factory that creates one peer transport per collaboration session.
abstract interface class PeerTransportFactory {
  /// Creates a peer transport for the supplied local role.
  PeerTransport createTransport({required CollaborationPeerRole role});
}

/// WebRTC-like peer transport boundary with preview, command, and chat lanes.
abstract interface class PeerTransport {
  /// Emits locally discovered ICE candidates.
  Stream<CollaborationIceCandidatePayload> get localIceCandidates;

  /// Emits decoded messages from the unreliable realtime preview lane.
  Stream<String> get realtimeMessages;

  /// Emits decoded messages from the reliable command lane.
  Stream<String> get commandMessages;

  /// Emits decoded messages from the reliable chat lane.
  Stream<String> get chatMessages;

  /// Emits readiness for each DataChannel lane.
  Stream<CollaborationLaneReadiness> get readyStates;

  /// Creates a local SDP offer and sets it as the local description.
  Future<CollaborationSdpPayload> createOffer();

  /// Sets a remote offer, creates an answer, and sets it locally.
  Future<CollaborationSdpPayload> createAnswer(CollaborationSdpPayload offer);

  /// Sets the remote SDP answer after this peer created an offer.
  Future<void> acceptAnswer(CollaborationSdpPayload answer);

  /// Adds a remote ICE candidate received over signaling.
  Future<void> addRemoteIceCandidate(
    CollaborationIceCandidatePayload candidate,
  );

  /// Sends a serialized preview envelope over the unreliable realtime lane.
  Future<void> sendRealtime(String message);

  /// Sends a serialized command envelope over the reliable command lane.
  Future<void> sendCommand(String message);

  /// Sends a serialized chat envelope over the reliable chat lane.
  Future<void> sendChat(String message);

  /// Closes all transport resources.
  Future<void> close();
}
