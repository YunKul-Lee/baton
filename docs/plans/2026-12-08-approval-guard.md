# approval-guard 구현 계획

Spec: docs/specs/2026-12-08-approval-guard-design.md · Intent: intent/2026-12-08-approval-guard.md · Status: approved

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `/baton:guard`가 저장소별 승인 규칙(내장 권한 규칙 + 필요할 때만 hook)을 승인받아 설치하게 한다.

**Architecture:** 판정 로직은 bash 스크립트 하나(`guard.sh`)에만 있고, 사례 파일 기반 테스트로 고정한다. `/baton:guard`는 Claude가 따르는 마크다운 절차이며, 템플릿을 대상 저장소의 `.claude/`로 복사·합친다.

**Tech Stack:** bash, sed, grep (guard.sh). Claude Code 플러그인 명령(markdown).

## Global Constraints

- guard.sh는 macOS와 Linux에서 bash와 기본 도구(`sed`, `grep`)만 쓴다. `jq`, `python3`를 쓰지 않는다.
- hook 규칙 파일 한 줄: `판정<TAB>이유<TAB>정규식(ERE)`. 판정은 `ask` 또는 `deny`. 빈 줄과 `#`로 시작하는 줄은 무시.
- hook 출력: `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"<판정>","permissionDecisionReason":"Baton guard: <이유>"}}`. 같은 판정의 이유가 여럿이면 `, `로 잇는다. 판정이 없으면 출력 없이 exit 0.
- 정규식은 명령의 줄바꿈을 공백으로 바꾼 한 줄 문자열에 맞춘다 (`grep`은 줄 단위라 여러 줄 명령을 놓치지 않게).
- deny가 ask보다 우선한다.
- 규칙 파일 없음, 판정 값 오류, 칸 수 오류, 잘못된 정규식(grep exit 2) → ask, 이유 `Baton guard: 규칙 파일 오류 — <내용>`.
- 규칙 파일 경로: 기본은 스크립트와 같은 폴더의 `guard-rules.txt`, `BATON_GUARD_RULES` 환경 변수로 바꿀 수 있다.
- hook 등록 명령: `"$CLAUDE_PROJECT_DIR"/.claude/hooks/guard.sh`, matcher `Bash`.
- 테스트 명령: `bash tests/guard_test.sh`.

## Review Focus

- 규칙 파일이 CRLF 줄바꿈이거나 줄 끝에 공백이 있어도 규칙이 정상 동작해야 한다 (Task 1 테스트에 포함).
- 이유에 한글, `"`, `\`가 들어가도 출력이 올바른 JSON이어야 한다 (Task 1 테스트에 포함).
- 명령에 `\\`(역슬래시)와 `\"`가 섞여 있어도 원래 명령 기준으로 판정해야 한다 (Task 1 사례에 포함).
- `#` 주석과 빈 줄만 있는 규칙 파일은 오류가 아니라 "규칙 없음"이므로 통과여야 한다 (Task 1 테스트에 포함).
- 저장소 경로에 공백이 있어도 hook이 실행되어야 한다: 등록 명령의 따옴표 (Task 2 settings 템플릿, Task 5 확인).

---

### Task 1: guard.sh와 판정 테스트

**Files:**
- Create: `skills/baton/templates/guard/guard.sh`
- Create: `tests/guard_test.sh`
- Create: `tests/guard_cases.txt`
- Create: `tests/fixtures/guard-rules.txt`

**Interfaces:**
- Produces: `guard.sh` — stdin으로 PreToolUse 입력 JSON을 받고, Global Constraints의 출력 형식으로 판정한다. 규칙 경로는 `BATON_GUARD_RULES` 또는 `$(dirname "$0")/guard-rules.txt`.
- Produces: `tests/guard_test.sh` — 인자 없이 실행, 실패 사례를 모두 출력하고 실패가 있으면 exit 1.

- [ ] **Step 1: 테스트 규칙 파일 작성** — `tests/fixtures/guard-rules.txt`

```
# 테스트용
ask	운영 DB 접속	(psql|mysql).*(prod|PROD_)
ask	DB 마이그레이션	(flyway|alembic upgrade)
deny	main 강제 푸시	git push.*(-f|--force).*main
deny	비밀 값 출력	cat .*\.env
```

- [ ] **Step 2: 사례 파일 작성** — `tests/guard_cases.txt`. 한 줄에 `기대판정<TAB>command 문자열(JSON 이스케이프된 그대로)<TAB>description(선택)`. 최소 사례:

```
pass	ls -la
pass	git status
pass	npm test
ask	psql $PROD_URL -c \"select 1\"
ask	cd db && alembic upgrade head
deny	git push --force origin main
deny	cat .env
deny	psql $PROD_URL && git push -f origin main
ask	echo \"a\\\\b\"; mysql -h prod-db
ask	psql \\\n  $PROD_URL
pass	echo hello	psql $PROD_URL 실행하지 않음
pass	git push origin feature
```

(`ask	psql \\\n  $PROD_URL`: 명령에 역슬래시+줄바꿈이 들어간 경우. 실제 명령은 `psql \` 줄바꿈 `  $PROD_URL`.)

- [ ] **Step 3: `tests/guard_test.sh` 작성** — 사례마다 `{"tool_name":"Bash","tool_input":{"command":"<2열>","description":"<3열>"}}`를 만들어 `BATON_GUARD_RULES=tests/fixtures/guard-rules.txt`로 guard.sh에 넣고, 출력의 `"permissionDecision":"(ask|deny)"`를 꺼내 비교한다(없으면 `pass`). 사례 파일 외에 다음 테스트를 같은 스크립트에 함수로 둔다.
  - `test_missing_rules`: 없는 경로 → `ask`, 이유에 `규칙 파일 오류` 포함.
  - `test_bad_line`: 판정이 `warn`인 줄 / 칸이 2개인 줄 → `ask`.
  - `test_bad_regex`: 정규식 `(psql` → `ask`.
  - `test_comments_only`: 주석과 빈 줄만 → 출력 없음, exit 0.
  - `test_crlf_rules`: Step 1 규칙을 CRLF로 바꾼 파일에서 `git push --force origin main` → `deny`.
  - `test_reason_json`: 이유가 `운영 "DB" \ 접속`인 규칙에 걸린 출력이 올바른 JSON(`python3 -m json.tool`로 확인; 테스트 쪽에서만 python3 사용)이고 이유 문자열이 그대로 복원됨.
  - `test_multi_reason`: ask 규칙 두 개에 걸리면 이유가 `Baton guard: 운영 DB 접속, DB 마이그레이션`.
  - `test_no_command`: `{"tool_name":"Read","tool_input":{"file_path":"/x"}}` → 출력 없음.

- [ ] **Step 4: 테스트 실행, 실패 확인**

Run: `bash tests/guard_test.sh`
Expected: guard.sh가 없어 모든 사례 FAIL, exit 1

- [ ] **Step 5: `guard.sh` 구현**

명령 꺼내기: 입력의 줄바꿈을 지워 한 줄로 만든 뒤 `sed -nE 's/.*"command"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p'`로 JSON 문자열 본문을 꺼낸다. 그다음 이스케이프를 푼다: `\n`→줄바꿈, `\t`→탭, `\"`→`"`, `\\`→`\` (먼저 `\\`를 임시 문자로 바꿔 두고 마지막에 `\`로 돌려야 `\\n`이 줄바꿈으로 잘못 풀리지 않는다). 규칙 줄은 `\r`과 줄 끝 공백을 지운 뒤 탭으로 나눈다. 판정 검사는 줄바꿈을 공백으로 바꾼 명령에 대해 `printf '%s' "$cmd" | grep -Eq -- "$re"`이며 exit 2는 규칙 오류로 처리한다. 이유 출력 시 `\`→`\\`, `"`→`\"`로 이스케이프한다. `chmod +x`.

- [ ] **Step 6: 테스트 통과 확인**

Run: `bash tests/guard_test.sh`
Expected: 모든 사례와 테스트 PASS, exit 0

- [ ] **Step 7: 커밋**

```bash
git add skills/baton/templates/guard/guard.sh tests/
git commit -m "feat(guard): guard.sh 판정 스크립트와 테스트"
```

### Task 2: 규칙과 settings 템플릿

**Files:**
- Create: `skills/baton/templates/guard/guard-rules.txt`
- Create: `skills/baton/templates/guard/settings.json`
- Modify: `tests/guard_test.sh` (템플릿 규칙 검사 추가)

**Interfaces:**
- Consumes: Task 1의 guard.sh, 규칙 형식.
- Produces: `/baton:guard`(Task 3)가 복사·참고하는 템플릿.

- [ ] **Step 1: 템플릿 규칙 검사 테스트 추가** — `test_template_rules`: `BATON_GUARD_RULES=skills/baton/templates/guard/guard-rules.txt`로 `git push --force origin main` → `deny`, `git push origin main` → 통과, `ls` → 통과.

- [ ] **Step 2: 실행해 실패 확인** — Run: `bash tests/guard_test.sh` / Expected: `test_template_rules` FAIL(파일 없음 → ask)

- [ ] **Step 3: `guard-rules.txt` 작성** — 형식 설명 주석과, 공통 기본 규칙 중 정규식이 필요한 것(main/master 강제 푸시 deny)과 주석 처리된 예시(운영 DB, 마이그레이션, 운영 배포)를 둔다.

- [ ] **Step 4: `settings.json` 작성** — `permissions.ask`에 `Edit(/.env*)` 류 파일 보호 예시와 `Bash(* migrate *)` 류 예시, `permissions.deny`에 `Bash(cat *.env*)` 류 예시, `hooks.PreToolUse`에 matcher `Bash`, `type: "command"`, `command: "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/guard.sh"`. 구체적인 규칙 목록은 빌더가 정한다.

- [ ] **Step 5: 확인**

Run: `bash tests/guard_test.sh && python3 -m json.tool skills/baton/templates/guard/settings.json >/dev/null && echo OK`
Expected: 테스트 PASS, `OK`

- [ ] **Step 6: 커밋** — `git commit -m "feat(guard): 규칙과 settings 템플릿"`

### Task 3: `/baton:guard` 명령

**Files:**
- Create: `commands/guard.md`

**Interfaces:**
- Consumes: Task 1·2 템플릿 경로(`baton` 스킬 폴더의 `templates/guard/`).

- [ ] **Step 1: `commands/guard.md` 작성** — 다른 명령과 같은 형식(frontmatter `description`, `argument-hint`, 첫 줄에 `baton:baton` 스킬 호출). 본문은 spec의 "`/baton:guard` 절차" 1~8단계를 그대로 옮긴다. 다음은 빠뜨리지 않는다.
  - 내장 규칙으로 표현할 수 있으면 내장 규칙. hook은 정규식 대안·옵션 조합이나 이유 표시가 필요할 때만.
  - 초안 표 열: 층, 판정, 이유, 패턴, 근거 파일, 걸려야 할 예시, 통과해야 할 예시.
  - hook 규칙의 예시는 템플릿 guard.sh와 초안 규칙 파일로 실제 실행해 판정을 적는다(`BATON_GUARD_RULES` 사용).
  - settings.json 합치기: 기존 내용 보존, 중복 없음, 승인 없는 삭제 없음. hook 규칙이 없으면 hook 등록도 하지 않음.
  - 비목표 한 줄: 보안 경계가 아니라 실수 방지 장치임을 사용자에게 알린다.
  - 커밋 메시지 `chore: baton guard 규칙`, `.claude/` 아래 바뀐 파일만.

- [ ] **Step 2: 확인**

Run: `claude plugin validate .`
Expected: `✔ Validation passed`

- [ ] **Step 3: 커밋** — `git commit -m "feat: /baton:guard 명령"`

### Task 4: 문서와 버전

**Files:**
- Modify: `README.md` (사용법 표, 저장소 구조, 적용 순서 3단계, 로드맵)
- Modify: `skills/baton/SKILL.md` (Maintain 행 또는 시작 판단에 `/baton:guard` 언급 — 재발 방지 장치로)
- Modify: `.claude-plugin/plugin.json` (`version` 0.3.0)

- [ ] **Step 1: README** — 사용법 표에 `/baton:guard` 행, 적용 순서 3단계에 `/baton:guard` 안내, 저장소 구조의 `hooks/` 줄 설명을 "guard.sh (hook 규칙이 있을 때만)"로, 로드맵 `- [x] v0.3 — 승인 규칙 설치 (/baton:guard)`, 릴리스 절차에 `bash tests/guard_test.sh` 추가.
- [ ] **Step 2: SKILL.md와 plugin.json 수정.**
- [ ] **Step 3: 확인** — Run: `bash tests/guard_test.sh && claude plugin validate .` / Expected: PASS, `✔ Validation passed`
- [ ] **Step 4: 커밋** — `git commit -m "docs: /baton:guard 사용법, v0.3.0"`

### Task 5: 예시 저장소에서 끝까지 확인

**Files:** 없음 (스크래치 폴더의 예시 저장소만 사용, 이 저장소는 바꾸지 않음)

- [ ] **Step 1: 예시 저장소 만들기** — 스크래치 폴더에 공백이 들어간 경로(`demo repo/`)로 git 저장소를 만들고 `.env`, `migrations/001.sql`, `scripts/db.sh`(`psql $PROD_DATABASE_URL`)를 둔다.
- [ ] **Step 2: `commands/guard.md` 절차대로 설치** — 초안 표가 위 세 위험 지점과 공통 규칙을 포함하는지, 승인 후 `.claude/settings.json`과(hook 규칙이 있으면) `.claude/hooks/`가 생기고 커밋되는지 확인.
- [ ] **Step 3: 비대화형 확인** — 예시 저장소에서 `claude -p`로 다음을 시키고 결과를 기록한다. `-p`에서는 ask도 응답할 사람이 없어 거부되며, Claude가 이유를 받는다.
  - `git push --force origin main` → 거부, 출력에 `Baton guard` 또는 deny 규칙 언급
  - `psql $PROD_DATABASE_URL -c 'select 1'` 실행 → 거부(ask)
  - `.env` 파일에 한 줄 추가(Edit) → 거부(ask)
  - `.env.local` 새 파일 만들기(Write) → 거부되는지 기록 (spec에서 확인하지 못한 항목: Edit 규칙이 Write에도 적용되는지)
  - `ls`와 `git status` → 정상 실행
- [ ] **Step 4: 대화형 확인(사용자)** — 사용자가 예시 저장소에서 `claude`를 열어 `psql` 명령 하나를 시키고 확인 창에 `Baton guard:` 이유가 보이는지 확인한다.
- [ ] **Step 5: 결과 정리** — Step 3·4 결과를 사용자에게 보고한다. Write 항목이 통과했다면 `Write(...)` 규칙을 템플릿과 명령에 추가하는 수정을 Task 2·3에 반영하고 다시 확인한다.

## 완료 기준

- `bash tests/guard_test.sh` 통과.
- `claude plugin validate .` 통과.
- Task 5 Step 3의 모든 항목이 기대대로이고, Step 4에서 사용자가 확인 창을 봤다.

## 위험과 되돌리는 방법

- 위험: sed 기반 JSON 추출이 예상 못 한 입력에서 명령을 잘못 꺼내 위험 명령을 통과시킨다. → 사례 파일에 입력을 추가해 재현하고 고친다. 내장 규칙이 기본 층이라 hook이 놓쳐도 내장 규칙은 그대로 동작한다.
- 위험: 규칙이 너무 넓어 평범한 명령을 막는다. → 설치 전 "통과해야 할 예시" 열로 잡고, 설치 후에는 `/baton:guard`를 다시 실행해 규칙을 고친다.
- 되돌리기: Baton 쪽은 이 plan의 커밋들을 revert한다. 설치 대상 저장소는 `chore: baton guard 규칙` 커밋을 revert한다.

## 추가 작업 (spec 변경 이력 2026-12-08 반영)

### Task 6: Bash로 하는 파일 수정 보호

**Files:**
- Modify: `skills/baton/templates/guard/guard-rules.txt` (`.env` hook ask 규칙)
- Modify: `commands/guard.md` (공통 기본 규칙, Edit 규칙과 hook 규칙 짝 만들기)
- Modify: `tests/guard_test.sh` (`test_template_env`)

- [ ] **Step 1: 실패하는 테스트** — `test_template_env`: 템플릿 규칙으로 `sed -i '' 's/x/y/' .env`, `echo A=1 >> .env`, `touch .env.local`, `set -a && . ./.env && set +a` → `ask`. `node -e "console.log(process.env.X)"`, `ls src/environment.ts`, `git status` → 통과.
- [ ] **Step 2: 실행해 실패 확인** — Run: `bash tests/guard_test.sh` / Expected: ask 사례 FAIL
- [ ] **Step 3: 규칙 추가** — `ask<TAB>.env 파일 접근 (Bash)<TAB>(^|[[:space:]/=<>'"(;&|])\.env`
- [ ] **Step 4: 통과 확인** — Run: `bash tests/guard_test.sh && /bin/bash tests/guard_test.sh` / Expected: 모두 PASS
- [ ] **Step 5: `commands/guard.md` 수정** — 공통 기본에 `.env` hook ask 추가, 3단계에 "`Edit(...)` 규칙을 만들면 같은 경로를 잡는 hook ask 규칙을 짝으로" 추가. Run: `claude plugin validate .`
- [ ] **Step 6: 커밋** — `fix(guard): Bash로 하는 파일 수정도 확인받기`
- [ ] **Step 7: 예시 저장소 갱신 후 사용자 재확인** — auto mode 세션에서 `.env` 수정과 `.env.local` 생성이 확인 창을 띄우는지.
