# ModuNote `lib/` Structure Plan

## 목표

`lib/` 구조는 아래 경계를 최상위부터 드러내야 한다.

- `editor_core/`: 에디터 엔진
- `workbench/`: 앱 셸과 workspace orchestration
- `app/`: 앱 부트스트랩

핵심 원칙:

- drawing/input hot path는 bloc와 분리한다.
- controller-bound canvas는 workbench presentation이 아니라 engine rendering으로 본다.
- 앱 셸 상태는 `WorkspaceBloc`가 관리한다.
- `editor_core`는 `workbench`, `app`, `flutter_bloc`를 import하지 않는다.

## 현재 권장 구조

```text
lib/
  editor_core/
    rendering/
      ink_canvas.dart

    input/
      ink_canvas_input_adapter.dart

    session/
      ink_editor_controller.dart

    domain/
      commands/
      entities/
      events/
      policies/
      state/

    infrastructure/
      runtime/
      persistence/
      ids/

  workbench/
    workspace/
      workspace_bloc.dart
      workspace_event.dart
      workspace_state.dart
      workspace_session_handle.dart
      workspace_session_factory.dart
      widgets/
        blank_note_workspace_screen.dart

  app/
    app.dart
    routing/

  main.dart
```

## 폴더별 책임

### `editor_core/rendering/`

역할:

- `InkCanvas`
- `CustomPainter`
- repaint boundary
- controller truth에 직접 바인딩되는 rendering surface

주의:

- generic `presentation/` 이름을 쓰지 않는다.
- workbench widget과 섞지 않는다.

### `editor_core/input/`

역할:

- 고빈도 pointer input
- tool/device-kind routing
- controller로의 hot-path forwarding

규칙:

- bloc import 금지
- repository import 금지

### `editor_core/session/`

역할:

- `InkEditorController`
- editor session host facade
- domain + infrastructure 조립

### `editor_core/domain/`

역할:

- command
- entity
- event
- policy
- state

규칙:

- 가능하면 순수 비즈니스 규칙만 둔다.

### `editor_core/infrastructure/`

역할:

- runtime
- persistence codec
- id generator

주의:

- editor 내부 인프라만 둔다.
- 앱 저장소나 클라우드 sync는 여기 두지 않는다.

### `workbench/workspace/`

역할:

- `WorkspaceBloc`
- `WorkspaceEvent`
- `WorkspaceState`
- `WorkspaceSessionHandle`
- workspace shell widget

규칙:

- coarse-grained shell action만 bloc event로 올린다.
- pointer sample, preview geometry, render-path data는 여기 두지 않는다.

### `app/`

역할:

- root `BlocProvider`
- `MaterialApp`
- app-wide bootstrapping
- 향후 routing

## Import Direction Rules

```text
app/ -> workbench/ -> editor_core/
app/ -> editor_core/
editor_core/ -> external packages only
```

이 규칙은 문서 선언만이 아니라 아래로 강제한다.

- `analysis_options.yaml`의 `import_lint`
- `test/architecture/editor_core_dependency_boundary_test.dart`

## 현재 change 범위에서 하지 않는 것

아래 폴더는 지금 미리 만들지 않는다.

- `workbench/toolbar/`
- `workbench/document/`
- `workbench/settings/`

이유:

- 빈 폴더는 Git이 추적하지 않는다.
- 실제 코드 추출 시점에 만드는 편이 더 실용적이다.

## 분리 기준 요약

- pen stroke, selection hit-test, active stroke preview, canvas repaint
  -> `editor_core`
- workspace boot, session ownership, toolbar shell state, undo/redo command dispatch
  -> `workbench`
- MaterialApp, root providers, routing
  -> `app`
