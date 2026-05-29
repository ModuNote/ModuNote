import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';
import 'package:modu_note/workbench/collaboration/signaling_client.dart';
import 'package:modu_note/workbench/collaboration/webrtc_peer_transport.dart';

/// Default signaling server URL used by local development builds.
const String defaultCollaborationSignalingUrl = String.fromEnvironment(
  'MODU_NOTE_SIGNALING_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

/// Creates the default collaboration coordinator for production UI.
CollaborationSessionCoordinator createDefaultCollaborationCoordinator({
  RemoteCollaborationSessionController? remoteSessionController,
}) {
  return CollaborationSessionCoordinator(
    signalingClient: DartIoSignalingClient(
      baseUri: Uri.parse(defaultCollaborationSignalingUrl),
    ),
    transportFactory: const WebRtcPeerTransportFactory(),
    remoteSessionController: remoteSessionController,
  );
}
