# ModuNote Architecture

## 목적

이 문서는 ModuNote가 왜 `editor_core`, `workbench`, `app`으로 나뉘는지와,
어떤 상태를 `WorkspaceBloc`가 맡고 어떤 상태를 `InkEditorController`가 계속
직접 관리하는지를 정리한다.

핵심 목표는 다음과 같다.

- 고빈도 드로잉 입력 경로를 앱 상태관리 레이어와 분리한다.
- 에디터 엔진과 앱 셸의 경계를 최상위 폴더부터 명확히 나눈다.
- 문서에 남아야 하는 변경과 세션/뷰 상태를 명확히 구분한다.
- `flutter_bloc`는 앱 셸과 workspace lifecycle orchestration에만 적용한다.
- 캔버스 hot path는 controller와 input pipeline이 계속 직접 처리한다.

## 최상위 구조

```text
lib/
  editor_core/
  contributions/
  workbench/
  app/
  main.dart
runtime_hosts/
  python/
  javascript/
```

이 구조는 VS Code의 editor core vs workbench 분리를 Flutter 프로젝트에 맞게
적용한 것이다.

### `editor_core/`

에디터 엔진 자체다. 아래 책임을 가진다.

- 고빈도 pointer/stylus 입력
- gesture 해석을 위한 input seam
- editor domain entity, command, policy
- `InkEditorController` 기반 session host
- runtime, ids, persistence codec 같은 editor 내부 인프라
- controller에 직접 바인딩되는 canvas rendering

중요 규칙:

- `editor_core`는 `workbench`를 import하지 않는다.
- `editor_core`는 `app`을 import하지 않는다.
- `editor_core`는 `flutter_bloc`를 import하지 않는다.

### `workbench/`

에디터 엔진을 감싸는 앱 셸이다. 아래 책임을 가진다.

- `WorkspaceBloc`, `WorkspaceEvent`, `WorkspaceState`
- workspace session lifecycle boot, replacement, shutdown
- toolbar, status pill, workbench-level widgets
- workbench-owned script runtime lifecycle and JSON-RPC host adapters
- low-frequency shell state 소비

`workbench/runtime/`는 Python/JavaScript 실행을 위한 앱 셸 런타임 경계다.
`ScriptRuntimeBloc`와 `ScriptRuntimeService`가 실행 상태, cancellation,
diagnostics, output history를 관리한다. desktop 첫 구현은 `runtime_hosts/`
아래의 Python/Node JSON-RPC host script를 subprocess로 실행하지만, 해당
process handle이나 JSON-RPC transport는 `WorkspaceState`, contribution
descriptor, editor core type에 저장하지 않는다.

중요 규칙:

- script runtime은 trusted local execution이며 filesystem sandbox가 아니다.
- subprocess working directory는 active workspace/collection root로 맞추되,
  외부 파일 접근 차단을 보장한다고 표현하지 않는다.
- app-provided workspace API를 추가할 때만 path normalization과 containment
  checks로 workspace root 밖 접근을 거부한다.
- runtime stdout/stderr는 structured `runtime.output` notification으로
  전달하고 JSON-RPC control stream과 섞지 않는다.

### `app/`

최상위 앱 부트스트랩이다.

- `MaterialApp`
- app theme
- root `BlocProvider`
- 향후 routing

## 계층 구분

실제 책임은 아래 4계층으로 이해하면 된다.

1. Input Engine
2. Intent / Command Resolution
3. Editor State Engine
4. App State Layer

### 1. Input Engine

고빈도 raw input 처리 계층이다.

예시:

- `pointer down/move/up/cancel`
- stylus / touch / mouse kind gating
- active stroke preview
- selection tap routing
- 향후 pan/zoom gesture routing

현재 구현:

- `editor_core/input/ink_canvas_input_adapter.dart`

### 2. Intent / Command Resolution

raw input을 의미 있는 editor action으로 바꾸는 경계다.

예시:

- draw stroke
- erase stroke/segment
- tap selection
- tool change
- undo / redo

현재 구현에서는 일부가 controller facade 안에 남아 있으며, 이후 더 세분화될 수 있다.

### 3. Editor State Engine

authoritative editor state를 관리한다.

예시:

- `InkEditorController`
- document mutation
- selection
- undo / redo ledger
- public/internal event dispatch

규칙:

- document mutation은 controller/domain이 authoritative하다.
- canvas render path는 controller truth에 직접 바인딩된다.
- shell UI는 이 controller truth를 mirrored snapshot으로 읽는다.

### 4. App State Layer

에디터 엔진 바깥의 앱 orchestration을 담당한다.

현재 구현:

- `workbench/workspace/workspace_bloc.dart`

책임:

- workspace startup event 처리
- borrowed vs owned session ownership 관리
- session replacement / shutdown
- low-frequency shell snapshot 관리
- tool select / eraser mode / undo / redo 같은 coarse-grained action dispatch

중요 규칙:

- `WorkspaceBloc`는 canvas pointer sample을 받지 않는다.
- preview geometry, active stroke points, render-path data를 bloc state에 넣지 않는다.
- bloc는 controller mutation이 성공한 뒤에만 matching shell state를 reflect한다.

## `WorkspaceBloc`와 `InkEditorController`의 관계

두 객체는 역할이 다르다.

### `InkEditorController`

실제 editor session을 소유하는 engine facade다.

담당:

- pointer handling
- stroke commit
- selection transform
- brush style update
- current page, selection, history truth

### `WorkspaceBloc`

workspace host다.

담당:

- session 생성/교체/종료
- `WorkspaceSessionHandle` ownership
- controller-backed shell snapshot hydration
- toolbar의 coarse action event 처리

즉, 구조는 다음과 같다.

```text
UI shell
  -> WorkspaceBloc
    -> WorkspaceSessionHandle
      -> InkEditorController
        -> editor_core domain/runtime/rendering
```

단, canvas pointer input만은 예외다.

```text
InkCanvas
  -> InkCanvasInputAdapter
    -> InkEditorController
```

이 경로는 bloc를 거치지 않는다.

## `WorkspaceSessionHandle`

`WorkspaceSessionHandle`는 app/workbench가 session을 다룰 때의 유일한 typed boundary다.

포함 surface:

- `InkEditorController controller`
- `InkEditorEventRuntime eventRuntime`
- ownership metadata

ownership rule:

- owned handle: `WorkspaceBloc`가 dispose한다.
- borrowed handle: caller가 dispose한다.

이 규칙 덕분에 테스트와 embedding surface는 borrowed handle을 주입할 수 있고,
앱 기본 부팅은 owned handle을 사용할 수 있다.

## `WorkspaceState`

`WorkspaceState`는 low-frequency shell UI의 단일 진실 공급원이다.

최소 field:

- lifecycle status
- active session handle
- shell snapshot
- typed failure snapshot

shell snapshot에는 현재 다음 정보가 mirrored 된다.

- selected tool
- selected eraser mode
- undo 가능 여부
- redo 가능 여부
- committed stroke count
- status label

중요 규칙:

- startup과 replacement는 모두 controller truth에서 snapshot을 hydrate한 뒤 `ready`를 emit한다.
- bloc는 기본값으로 shell state를 추측하지 않는다.
- rejected command가 발생해도 bloc state가 controller truth와 diverge하면 안 된다.

## 현재 deferred 범위

이번 단계에서 일부는 의도적으로 미뤘다.

- keyboard/semantics canvas support
- desktop trackpad pan/zoom
- toolbar/document/settings 영역의 추가 분리
- multi-document tab orchestration
- sync 전용 bloc 분리
- canvas repaint invalidation 고도화

## Import Direction Rules

구조의 핵심 가치는 단방향 의존성이다.

```text
app/
  -> workbench/
  -> editor_core/

workbench/
  -> editor_core/

editor_core/
  -> 외부 패키지, dart:*
```

강제 수단:

- `analysis_options.yaml`의 `import_lint`
- `test/architecture/editor_core_dependency_boundary_test.dart`

즉, 문서 규칙만이 아니라 lint와 test로 회귀를 막는다.
