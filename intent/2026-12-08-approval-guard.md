# Intent: approval-guard

Author: YunKul Lee · Status: building · Source: 아이디어 (README 로드맵 "승인 hook 예시")

## 문제

README의 "기존 운영 시스템 적용 순서" 3단계는 사람이 반드시 확인해야 하는 작업(운영 DB, 마이그레이션, 배포 설정, 비밀 값)을 hook으로 막으라고 하지만, Baton은 그 방법을 주지 않는다. Baton 사용자는 hook 형식과 스크립트를 직접 알아내야 하고, 결국 이 단계를 건너뛰고 CLAUDE.md에 "하지 마"라고 적는 것으로 대신하게 된다. 핵심 원칙 3번 "지시보다 장치"를 Baton 스스로 지원하지 못하는 상태다. 아직 실제 사고는 없다.

## 원하는 결과

`/baton:guard` 명령이 저장소의 위험 지점을 찾아 규칙 초안을 만들고, 사용자 승인을 받아 `.claude/`에 설치하고 커밋한다. 규칙은 두 종류다.

- `ask`: 실행 전에 사람에게 확인을 받는다.
- `deny`: 실행을 막는다.

설치는 두 층으로 한다.

- 기본: Claude Code 내장 권한 규칙(`.claude/settings.json`의 `permissions.ask` / `permissions.deny`). 명령 앞부분으로 잡히는 규칙은 모두 여기에 둔다. 스크립트가 필요 없다.
- 필요할 때만: 내장 규칙으로 잡을 수 없는 규칙(명령 가운데의 패턴, 사람이나 Claude에게 이유를 보여 줘야 하는 것)이 있을 때만 PreToolUse hook(guard 스크립트 + 규칙 파일)을 함께 설치한다. Baton은 이 hook의 템플릿을 제공한다.

성공 확인:

- 예시 저장소 하나에 `/baton:guard`로 설치한 뒤 Claude에게 위험 명령을 시키면, `ask` 규칙은 확인 창을 띄우고 `deny` 규칙은 막는다. `ls`, `git status`, 테스트 실행 같은 평범한 명령은 막히지 않는다.
- guard 스크립트(hook)에 예시 명령 목록을 넣어 ask / deny / 통과 판정이 기대와 같은지 확인하는 자동 테스트가 있고, 통과한다.

## 영향받는 사용자와 시스템

- Baton을 기존 운영 시스템에 적용하는 사용자.
- 설치 대상 저장소의 `.claude/settings.json`과 `.claude/hooks/`.
- Baton 플러그인: 템플릿(`skills/baton/templates/`), 새 명령(`commands/guard.md`), README.

## 제약

- macOS와 Linux만 지원한다. bash와 기본 도구만 쓰고, `jq` 같은 추가 설치를 요구하지 않는다.
- 하지 않을 것: 플러그인이 hook을 전역으로 등록하지 않는다. 무엇이 위험한지는 저장소마다 다르므로, hook은 저장소마다 설치하고 승인받는다.
- 하지 않을 것: Windows 지원.

## 열린 질문

- [ ] hook 입력(JSON)을 추가 설치 없이 어떻게 읽을까? (예: `python3`가 있다고 가정해도 되는가)
- [ ] 이번 범위에 Bash 명령 외에 Edit·Write 도구(예: `.env`, `infra/prod/` 파일 수정) 보호도 넣을까?
- [ ] 규칙 형식: 정규식으로 할까, 더 단순한 패턴으로 할까? 너무 넓게 막거나 빠뜨리는 실수를 설치 시점에 어떻게 잡을까?
- [ ] `/baton:guard`가 위험 지점을 찾는 근거는 무엇일까? (DB 클라이언트, 마이그레이션 도구, 배포 설정, `.env` 등)
- [ ] 이미 `.claude/settings.json`에 다른 hook이 있으면 어떻게 합칠까? 다시 실행하면 규칙을 갱신할까?
- [ ] 자동 테스트는 이 저장소에서 어떤 명령으로 실행할까? (이 저장소에는 아직 테스트 명령이 없다)
