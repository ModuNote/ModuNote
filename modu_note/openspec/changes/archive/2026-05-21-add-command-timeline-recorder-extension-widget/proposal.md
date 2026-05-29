# Change: Add Command Timeline Recorder Extension Widget

## Why
ModuNote needs a simple extension-driven classroom widget that can record
extension-triggered editor commands over time and replay them later. This gives
the extension system a practical macro-style widget using the existing command
bridge instead of adding raw input or canvas-recording APIs.

## What Changes
- Add a project-local TypeScript HTML extension package for a command timeline
  recorder widget.
- Provide record, stop, clear, replay, undo, and redo controls in the widget.
- While recording, capture each widget-triggered undo/redo command with elapsed
  time and command arguments.
- During replay, execute the recorded commands through the existing
  `moduNote.commands.execute` bridge using the original relative timing.
- Keep recordings in widget memory for the first version; no host persistence or
  new privileged extension host API is required.

## Impact
- Affected specs: `command-timeline-recorder`
- Affected code:
  - `extensions/command-timeline-recorder/`
  - extension package build/test files
  - focused extension discovery and bridge/workspace integration tests proving
    the package appears as a dockable extension panel and routes allowed
    commands through the existing bridge

## Assumptions
- The first version records only commands executed from the recorder widget
  itself.
- App toolbar undo/redo clicks are not captured unless a future host command
  execution event API is added.
- Replay means re-executing recorded commands with the same relative timing, not
  rendering a video or replaying raw pointer movement.
- Undo/redo replay results depend on the current editor history state at replay
  time.
