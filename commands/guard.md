---
description: 저장소의 위험 지점을 찾아 승인 규칙(ask/deny)을 만들고 승인받아 .claude/에 설치한다
argument-hint: "[추가로 막을 작업 설명 — 비워 두면 저장소를 훑어 초안을 만듦]"
---

저장소에 Baton guard 규칙을 설치하거나 갱신한다. 먼저 `baton:baton` 스킬을 불러 승인 규칙을 따른다. 템플릿은 `baton` 스킬 폴더의 `templates/guard/`에 있다 (`guard.sh`, `guard-rules.txt`, `settings.json`).

추가 요청: $ARGUMENTS

규칙은 두 층이다.

- **내장 규칙** (기본): `.claude/settings.json`의 `permissions.ask` / `permissions.deny`. Bash 규칙의 `*`는 어디에나 올 수 있고(`Bash(psql *PROD*)`), `&&`·`|`로 이어진 명령도 하위 명령마다 검사된다. 파일은 `Edit(/path/**)` (gitignore 패턴, `/`는 프로젝트 루트).
- **hook 규칙** (필요할 때만): `.claude/hooks/guard-rules.txt`의 `판정<TAB>이유<TAB>정규식` 줄. 정규식 대안이나 옵션 조합이 필요하거나(`git push.*(-f|--force).*main`), 확인 창이나 Claude에게 이유를 보여 줘야 할 때 쓴다.
- **파일 보호는 짝으로**: `Edit(...)` 규칙은 Edit·Write 도구에만 적용된다. Claude는 Bash로도 파일을 고치므로(`sed -i`, `>>`, `touch`, `cp`), 파일·폴더 보호 규칙을 만들 때마다 같은 경로를 Bash 명령에서 잡는 hook ask 규칙을 함께 만든다.

1. **기존 설정 읽기**: `.claude/settings.json`의 `permissions.ask` / `permissions.deny`와 `.claude/hooks/guard-rules.txt`를 읽어 지금 규칙 표를 만든다. 없으면 빈 표로 시작한다.
2. **저장소 훑기**: 위험 지점을 찾는다. 찾은 근거(파일 경로)를 함께 적는다.
   - DB: DB 클라이언트 사용(`psql`, `mysql`, `mongosh`, `redis-cli` 등)과 접속 정보 변수 이름(`*PROD*`, `DATABASE_URL`).
   - 마이그레이션: 도구(`flyway`, `alembic`, `prisma migrate`, `rails db:migrate` 등)와 마이그레이션 폴더.
   - 배포: `kubectl`, `helm`, `terraform`, 배포 workflow(`.github/workflows/`), 배포 스크립트와 설정 폴더.
   - 비밀 값: `.env*`, 자격 증명 파일.
   - 공통 기본: main/master 강제 푸시 deny(hook), `.env` 출력 deny(`Bash(cat *.env*)`), `.env*` 수정 ask(`Edit(/.env*)`)와 그 짝인 Bash의 `.env` 접근 ask(hook). 템플릿 `guard-rules.txt`의 공통 규칙을 그대로 쓴다.
   - 추가 요청이 있으면 그것도 규칙으로 만든다.
3. **규칙 초안 표**: 규칙마다 다음 열을 채운다: 층(내장/hook), 판정, 이유, 패턴, 근거 파일, 걸려야 할 예시, 통과해야 할 예시. 내장 규칙으로 표현할 수 있으면 내장 규칙을 쓴다. `Edit(...)` 규칙에는 같은 경로의 Bash용 hook ask 규칙을 짝으로 붙인다(예: `Edit(/migrations/**)` ↔ `(^|[[:space:]/=<>'"(;&|])migrations/`). 평범한 명령(`ls`, `git status`, 테스트·빌드 명령)이 걸리지 않게 패턴을 좁힌다. 다시 실행한 경우에는 지금 규칙과의 차이(추가, 변경, 삭제 제안)로 보여 준다.
4. **예시 실행**: hook 규칙은 초안 규칙 파일을 임시 파일로 쓰고, 템플릿 `guard.sh`로 예시를 실제로 실행해 판정을 표에 적는다.
   ```bash
   cmd='<예시 명령>'
   esc="$(printf '%s' "$cmd" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"   # JSON 문자열로 이스케이프: \ 먼저, 그다음 "
   printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$esc" \
     | BATON_GUARD_RULES=<임시 규칙 파일> bash <템플릿 경로>/guard.sh
   ```
   출력이 없으면 통과, 있으면 `permissionDecision` 값이 판정이다. 내장 규칙은 문법에 따른 예상 판정을 적는다. 기대와 다르면 패턴을 고친 뒤 다시 실행한다.
5. **승인 받기**: 표를 보여 주고 승인을 묻는다. 이 장치는 실수 방지용이며 보안 경계가 아니라는 점(스크립트 파일을 만들어 실행하는 식의 우회는 막지 못함)을 한 줄로 함께 알린다. 수정 요청이 오면 반영하고 4부터 다시 한다.
6. **설치**:
   - `.claude/settings.json`: 기존 내용을 보존하고 합친다. 같은 규칙은 한 번만 넣고, 승인되지 않은 규칙 삭제나 다른 설정 변경은 하지 않는다.
   - hook 규칙이 있으면: 템플릿 `guard.sh`를 `.claude/hooks/guard.sh`로 복사하고 실행 권한을 준다(`chmod +x`). 승인된 hook 규칙으로 `.claude/hooks/guard-rules.txt`를 쓴다(템플릿의 머리 주석 유지). `hooks.PreToolUse`에 matcher `Bash`, 명령 `bash "$CLAUDE_PROJECT_DIR"/.claude/hooks/guard.sh`를 등록한다(실행 권한이 빠져도 동작하도록 `bash`로 실행)(이미 있으면 다시 넣지 않음).
   - hook 규칙이 하나도 없으면 hook 파일을 만들지 않고 hook도 등록하지 않는다.
7. **커밋**: `chore: baton guard 규칙` 메시지로 `.claude/` 아래 바뀐 파일만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
8. **확인 안내**: 규칙마다 시험해 볼 명령 하나씩과 평범한 명령 하나를 안내한다. 설정은 새 세션에서 확실히 반영되므로, 새 세션에서 시험하라고 알린다.
