# ModuNote Flutter App

ModuNote is a modular handwriting-first note workspace. This Flutter app is the
client for the self-directed project described in the repository root.

## Current Scope

- Replace the generated Flutter counter example with a project-specific shell
- Prepare the app structure for ink input, document modeling, and PDF overlay
- Keep specs, tests, and project conventions aligned from the start

## Development

```bash
flutter pub get
flutter run
flutter test
```

## Conventions

- Use explicit types and documentation comments for public APIs
- Add or update tests with each behavior change
- Follow OpenSpec before larger capability work in `openspec/`

## Key Files

- `lib/main.dart`: app entry point and initial scaffold
- `test/widget_test.dart`: baseline widget tests for the home screen
- `openspec/project.md`: project conventions and architectural guidance
