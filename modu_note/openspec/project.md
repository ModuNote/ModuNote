# Project Context

## Purpose
ModuNote is a modular note-taking platform focused on handwriting, PDF
annotation, and extension-driven classroom workflows. The immediate goal is to
deliver a stable Flutter client that can evolve from a local ink app into a
collaborative extensible platform.

## Tech Stack
- Dart 3 / Flutter
- CustomPainter-based ink rendering
- Widget and unit tests with `flutter_test`
- FastAPI + WebSocket planned for collaboration after the standalone app phase

## Project Conventions

### Code Style
- Always declare explicit types where practical and always declare return types
- Add documentation comments to public APIs
- Keep files focused on a single responsibility
- Prefer small widgets and composition over deeply nested build methods
- Use `snake_case` for files, `PascalCase` for types, and `camelCase` for
  members

### Architecture Patterns
- Organize code by feature as the app grows: `ink`, `document`, `toolbar`,
  `pdf`, `extensions`
- Separate presentation, document state, and rendering concerns
- Treat notes and strokes as durable domain objects with stable identifiers
- Prefer platform-visible metadata to use the `ModuNote` product name

### Testing Strategy
- Add tests for every behavior change
- Start with unit tests for document and stroke models
- Use widget tests for screen-level behavior and critical UI flows
- Keep smoke coverage for the app entry point and the current home scaffold

### Git Workflow
- Use short-lived branches with the `codex/` prefix when a branch is needed
- Write detailed Conventional Commit messages in English
- Do not amend published commits unless explicitly requested

## Domain Context
The product is not a generic note app. Its differentiator is an extensible
workflow around handwriting, PDF annotation, and classroom presentation use
cases. Early work should prioritize ink quality and document structure over
network collaboration or marketplace features.

## Important Constraints
- A single semester schedule limits scope, so core ink quality comes first
- Large architecture shifts and new capabilities should go through OpenSpec
- The project requires explicit types, documentation comments, and tests
- Avoid committing to heavyweight collaboration or plugin distribution features
  before the standalone app foundation is stable

## External Dependencies
- Flutter SDK and platform toolchains
- Future collaboration backend planned with FastAPI + WebSocket
- PDF rendering and export packages will be selected once the ink core is in
  place
