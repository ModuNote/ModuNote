# ModuNote

ModuNote는 손글씨 기반 노트 작성 환경에 확장 기능과 실시간 협업 기능을 결합한 모듈형 필기 플랫폼입니다. Flutter 데스크톱 앱을 중심으로 문서/페이지 관리, 잉크 입력, 확장 패널, 스크립트 런타임, WebRTC 기반 협업 기능을 제공합니다.

## 소프트콘 링크

https://softcon.ajou.ac.kr/works/works.asp?uid=2329

## 구성

- `modu_note/`: Flutter 기반 ModuNote 클라이언트입니다.
- `modu-note-extension/`: ModuNote 확장 프로그램 템플릿과 예제 확장입니다.
- `modu-note-server/`: 협업 시그널링 및 서버 기능을 위한 FastAPI 프로젝트입니다.

## 주요 기능

- 손글씨 입력을 위한 잉크 캔버스와 편집기 구조
- 로컬 컬렉션 기반 문서/페이지 저장
- HTML 패널 확장을 불러오는 확장 호스트
- `.mnext` 확장 패키지 생성 및 가져오기
- Gemini 스크린샷 보조, 명령 매크로, Pomodoro, 계산기, 시계 예제 확장
- WebRTC 기반 원격 협업 세션과 채팅 메시지 처리
- Python/JavaScript 스크립트 런타임 연동 기반

## 실행

```bash
cd modu_note
flutter pub get
flutter run
```

```bash
cd modu-note-extension
npm install
npm run check
```

```bash
cd modu-note-server
uv sync
uv run fastapi dev modu_note_server/app.py
```

## 테스트

```bash
cd modu_note
flutter test
```

```bash
cd modu-note-extension
npm test
```

```bash
cd modu-note-server
uv run pytest
```
