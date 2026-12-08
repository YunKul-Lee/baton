# approval-guard 설계

Intent: intent/2026-12-08-approval-guard.md · Status: approved

## 의도와 이유

README의 "기존 운영 시스템 적용 순서" 3단계(승인 hook)를 Baton이 직접 지원한다. 지금은 사용자가 hook 형식을 직접 알아내야 해서 이 단계를 건너뛰고 CLAUDE.md의 지시로 대신하게 된다. 핵심 원칙 3번 "지시보다 장치"에 맞게, 위험한 작업을 실제로 멈추는 규칙을 저장소마다 승인받아 설치하는 `/baton:guard`를 만든다.

## 목표 / 비목표 / 실패로 볼 것

목표

- `/baton:guard`가 저장소의 위험 지점을 찾아 규칙 초안을 만들고, 승인받아 `.claude/`에 설치하고 커밋한다.
- 규칙은 `ask`(사람 확인)와 `deny`(차단) 두 종류이고, Bash 명령과 파일 수정 둘 다 다룬다. 파일 수정은 Edit·Write 도구뿐 아니라 Bash로 고치는 경우(`sed -i`, `>>`, `touch`, `. ./.env`)도 포함한다.
- 대부분의 저장소는 Claude Code 내장 권한 규칙만으로 끝나고, 스크립트는 필요할 때만 설치된다.

비목표

- 보안 경계. 이 장치는 실수 방지용이다. Claude가 스크립트 파일을 만들어 실행하거나 변수로 명령을 감추는 식의 우회는 막지 못한다.
- 플러그인 차원의 전역 hook 등록.
- Windows 지원.

실패로 볼 것

- `ls`, `git status`, 테스트 실행 같은 평범한 명령이 확인 창을 띄우거나 막힌다.
- 설치 후 위험 명령이 확인 없이 실행된다.
- `/baton:guard`가 사용자 승인 없이 기존 settings 내용이나 규칙을 지운다.
- 규칙 파일이 없거나 깨졌을 때 hook이 모든 명령을 그대로 통과시킨다.

## 제약

- macOS와 Linux. hook 스크립트는 bash와 기본 도구(`sed`, `grep`)만 쓴다. `jq`, `python3`를 요구하지 않는다. 최근 macOS에는 `python3`가 기본으로 깔려 있지 않다.
- Claude Code의 권한 규칙 문법과 PreToolUse hook 출력 형식을 따른다.
  - 내장 규칙: `permissions.ask` / `permissions.deny`. Bash 규칙의 `*`는 어디에나 올 수 있고, `&&`, `|`, 서브셸로 이어진 명령은 하위 명령마다 검사된다. 파일 규칙(`Edit(...)`)은 gitignore 패턴이며 `/path`는 프로젝트 루트 기준이다. `Edit(...)` 규칙은 파일 편집 도구에만 적용되고 Bash 명령에는 적용되지 않는다 (예시 저장소의 auto mode 세션에서 Claude가 `.env`를 `sed -i`로 고쳐 규칙을 피한 것을 확인함). ask 규칙은 auto·bypassPermissions 모드에서도 확인을 받는다.
  - hook: 입력은 stdin JSON(`tool_input.command`). 출력 `hookSpecificOutput.permissionDecision`이 `"ask"`면 확인 창에 `permissionDecisionReason`을 보여 주고, `"deny"`면 막고 이유를 Claude에게 전한다. 아무것도 출력하지 않고 0으로 끝나면 평소 권한 흐름을 따른다.

## 접근법

| | 방식 | 장점 | 단점 |
|---|---|---|---|
| A | hook 스크립트만 (guard.sh + 정규식 규칙 파일) | 정규식으로 무엇이든 잡고, 이유를 보여 줌 | 모든 저장소에 스크립트 관리 부담, JSON 파싱 문제 |
| B | 내장 권한 규칙만 | 스크립트 없음, 가장 견고함 | 정규식(여러 대안, 옵션 조합)을 못 쓰고, 이유를 보여 줄 수 없음 |
| C | 내장 규칙 기본 + 필요할 때만 hook | B의 단순함을 기본으로, A가 필요한 규칙에만 스크립트 | 규칙이 두 곳에 나뉨 |

**선택: C.** 내장 규칙으로 표현할 수 있는 규칙은 모두 내장 규칙에 둔다. 정규식이 필요하거나 이유를 보여 줘야 하는 규칙이 있을 때만 hook을 설치한다. 규칙이 두 곳에 나뉘는 단점은 `/baton:guard`가 설치 전과 다시 실행할 때 두 층을 한 표로 보여 주는 것으로 줄인다.

## 결정된 설계

### 구성 요소

Baton 저장소

| 파일 | 역할 |
|---|---|
| `commands/guard.md` | `/baton:guard` 명령 절차 |
| `skills/baton/templates/guard/guard.sh` | PreToolUse hook 스크립트 |
| `skills/baton/templates/guard/guard-rules.txt` | hook 규칙 예시 |
| `skills/baton/templates/guard/settings.json` | 내장 규칙과 hook 등록 예시 |
| `tests/guard_test.sh` | guard.sh 판정 테스트 (`bash tests/guard_test.sh`) |
| `tests/guard_cases.txt` | 테스트 사례: 기대 판정과 입력 명령 |

설치 대상 저장소

| 파일 | 언제 |
|---|---|
| `.claude/settings.json`의 `permissions.ask` / `permissions.deny` | 항상 |
| `.claude/settings.json`의 `hooks.PreToolUse` (matcher `Bash`, 명령 `"$CLAUDE_PROJECT_DIR"/.claude/hooks/guard.sh`) | hook 규칙이 있을 때만 |
| `.claude/hooks/guard.sh`, `.claude/hooks/guard-rules.txt` | hook 규칙이 있을 때만 |

### hook 규칙 파일 형식

```
# 판정<TAB>이유<TAB>정규식(ERE)
ask	운영 DB 접속	(psql|mysql).*(prod|PROD_)
deny	main 강제 푸시	git push.*(-f|--force).*main
```

- 한 줄에 규칙 하나. 빈 줄과 `#`로 시작하는 줄은 무시한다.
- 판정은 `ask` 또는 `deny`. 정규식은 `grep -E`로 명령 전체 문자열에 맞춘다(대소문자 구분).

### guard.sh 데이터 흐름

1. stdin에서 JSON을 읽고, `sed`로 `tool_input.command` 문자열을 꺼낸다. `\"`, `\\`, `\n`, `\t` 이스케이프를 풀어 실제 명령으로 만든다. `command`가 없으면(다른 도구) 아무것도 하지 않고 끝낸다.
2. 규칙 파일을 읽는다. 경로는 스크립트와 같은 폴더의 `guard-rules.txt`이고, 테스트에서는 `BATON_GUARD_RULES` 환경 변수로 바꿀 수 있다.
3. 모든 규칙을 검사한다. `deny`에 하나라도 걸리면 deny, 아니면 `ask`에 걸리면 ask, 아무것도 안 걸리면 출력 없이 0으로 끝낸다.
4. 판정이 있으면 `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"<판정>","permissionDecisionReason":"Baton guard: <이유>"}}`를 출력한다. 이유 문자열의 `"`와 `\`는 이스케이프한다. 여러 규칙에 걸리면 같은 판정의 이유를 `, `로 이어 붙인다.

### 오류 처리

- 규칙 파일이 없거나, 판정이 `ask`/`deny`가 아니거나, 칸 수가 맞지 않는 줄이 있으면 ask로 처리하고 이유에 문제를 적는다("Baton guard: 규칙 파일 오류 — <내용>"). 장치가 망가졌을 때 위험한 쪽으로 열리지 않게 한다.
- 정규식 자체가 잘못되어 `grep`이 2를 반환하면 같은 방식으로 ask 처리한다.

### `/baton:guard` 절차

1. **기존 설정 읽기**: `.claude/settings.json`의 `permissions.ask` / `permissions.deny`와 `.claude/hooks/guard-rules.txt`를 읽어 지금 규칙 표를 만든다.
2. **저장소 훑기**: 위험 지점을 찾는다.
   - DB: DB 클라이언트 사용(`psql`, `mysql`, `mongosh`, `redis-cli` 등)과 접속 정보 변수 이름(`*PROD*`, `DATABASE_URL`).
   - 마이그레이션: 도구(`flyway`, `alembic`, `prisma migrate`, `rails db:migrate` 등)와 마이그레이션 폴더.
   - 배포: `kubectl`, `helm`, `terraform`, 배포 workflow, 배포 스크립트.
   - 비밀 값: `.env*`, 자격 증명 파일.
   - 공통 기본: main/master 강제 푸시 deny(hook), `.env` 출력 deny(`Bash(cat *.env*)`), `.env*` 수정 ask(`Edit(/.env*)`), Bash 명령에 `.env`가 들어가면 ask(hook).
3. **규칙 초안 표**: 규칙마다 층(내장/hook), 판정, 이유, 패턴, 찾은 근거(파일 경로), 걸려야 할 예시, 통과해야 할 예시를 적는다. 내장 규칙으로 표현할 수 있으면 내장 규칙을 쓴다. hook은 정규식 대안·옵션 조합이 필요하거나 이유를 보여 줘야 할 때만 쓴다. 단, 파일·폴더 보호 규칙(`Edit(...)`)을 만들면 같은 경로를 Bash 명령에서 잡는 hook ask 규칙을 짝으로 함께 만든다. Bash로 파일을 고치는 경우를 내장 규칙으로는 잡을 수 없기 때문이다. 다시 실행한 경우에는 지금 규칙과의 차이(추가, 변경, 삭제 제안)로 보여 준다.
4. **예시 실행**: hook 규칙은 초안 규칙 파일과 템플릿 guard.sh로 예시 명령을 실제로 실행해 판정을 표에 적는다. 내장 규칙은 문법에 따른 예상 판정을 적는다.
5. **승인 받기**: 표를 보여 주고 승인을 묻는다. 수정 요청이 오면 반영하고 4부터 다시 한다.
6. **설치**: settings.json은 기존 내용을 보존하고 합친다(같은 규칙은 한 번만, 승인되지 않은 삭제는 하지 않음). hook 규칙이 있으면 guard.sh와 guard-rules.txt를 복사하고 실행 권한을 주고 hook을 등록한다. hook 규칙이 하나도 없으면 hook을 등록하지 않는다.
7. **커밋**: `chore: baton guard 규칙` 메시지로 `.claude/` 아래 바뀐 파일만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
8. **확인 안내**: 규칙마다 시험해 볼 명령 하나씩과 평범한 명령 하나를 안내한다. 설정이 지금 세션에 반영되지 않았으면 새 세션에서 시험하라고 알린다.

### 테스트

`tests/guard_cases.txt`는 한 줄에 `기대판정<TAB>명령`을 적는다(기대판정: `ask`, `deny`, `pass`). `tests/guard_test.sh`는 테스트용 규칙 파일로 각 명령을 hook 입력 JSON으로 감싸 guard.sh에 넣고, 출력의 판정을 비교한다. 실패한 사례를 모두 출력하고 하나라도 실패하면 1로 끝난다. 사례에는 최소한 다음이 들어간다.

- 평범한 명령 통과(`ls`, `git status`, `npm test`)
- ask 규칙, deny 규칙 각각 걸림
- ask와 deny에 동시에 걸리면 deny
- 이스케이프된 따옴표와 줄바꿈이 있는 명령
- `description` 필드에만 패턴이 들어간 입력은 통과
- 규칙 파일 없음, 잘못된 줄 → ask
- 템플릿의 `.env` 규칙: `sed -i … .env`, `echo A=1 >> .env`, `touch .env.local`, `. ./.env` → ask. `node -e "process.env.X"`, `ls src/environment.ts` → 통과

## 빌더에게 맡긴 것

- `sed`로 `tool_input.command`를 꺼내는 구체적인 식. 테스트 사례를 통과하면 된다.
- 템플릿 `guard-rules.txt`와 `settings.json` 예시에 넣을 규칙의 구체적인 목록.
- 저장소 훑기에서 쓸 구체적인 검색어 목록.
- README에 `/baton:guard` 사용법과 로드맵 갱신 문구.

## intent의 열린 질문에 대한 답

- [x] hook 입력(JSON)을 추가 설치 없이 어떻게 읽을까? → `sed`로 `tool_input.command`만 꺼낸다. `python3`는 최근 macOS에 기본 설치되어 있지 않아 쓰지 않는다. JSON 전체에 패턴을 맞추면 `description` 필드에 걸리므로 명령만 꺼낸다.
- [x] Bash 명령 외에 Edit·Write 보호도 넣을까? → 넣는다. Edit·Write 도구는 내장 `Edit(...)` 규칙으로, 같은 경로를 Bash로 건드리는 명령은 짝이 되는 hook ask 규칙으로 막는다.
- [x] 규칙 형식과 실수 방지 → 내장 규칙은 Claude Code 문법, hook 규칙은 `판정⇥이유⇥ERE`. 설치 전에 규칙마다 걸려야 할 예시와 통과해야 할 예시를 표로 보여 주고, hook 규칙은 실제로 실행해 확인한다.
- [x] 위험 지점을 찾는 근거 → DB 클라이언트와 접속 정보, 마이그레이션 도구와 폴더, 배포 설정, `.env*`와 자격 증명 파일, 그리고 공통 기본 규칙. ("`/baton:guard` 절차" 2단계)
- [x] 기존 settings와 합치기, 다시 실행 → 기존 내용을 보존해 합치고 중복은 넣지 않는다. 다시 실행하면 지금 규칙과의 차이를 보여 주고 승인 없이 지우지 않는다.
- [x] 이 저장소의 테스트 명령 → `bash tests/guard_test.sh`.

## 변경 이력

- 2026-12-08: 예시 저장소에서 실제로 확인해 보니, Claude가 `.env`를 Bash(`sed -i`, `touch`)로 고쳐 `Edit(...)` 규칙을 피했다. "파일 보호는 내장 규칙으로만"을 철회하고, 파일 보호 규칙마다 Bash용 hook ask 규칙을 짝으로 두도록 바꿨다.
