# Change: Add realtime collaboration network client

## Why
ModuNote needs a collaboration network layer that can stream live pen previews
with low latency while applying final editor commands reliably and consistently
between peers.

## What Changes
- Add a Flutter collaboration client boundary for signaling and WebRTC peer
  transport.
- Use `flutter_webrtc` as the first concrete WebRTC adapter behind the peer
  transport boundary.
- Use one unreliable unordered DataChannel for realtime preview samples.
- Use one reliable ordered DataChannel for durable editor commands.
- Correlate preview traffic and final commands with stable interaction IDs so
  remote previews can be removed when authoritative commands arrive.
- Keep high-frequency pointer data out of `WorkspaceBloc` and preserve the
  existing editor core/workbench dependency boundaries.
- Keep joined client sessions isolated from the local note collection until a
  follow-up remote workspace UI explicitly imports or saves a copy.

## Impact
- Affected specs: `realtime-collaboration-client`
- Affected code: future `lib/workbench/collaboration`, WebRTC/signaling
  adapters, editor event subscriptions, remote preview storage, and tests
- Related server change: matching `add-realtime-collaboration-network` proposal
  in the FastAPI signaling repository
