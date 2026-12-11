---
description: 저장소에 맞춘 REVIEW.md(intent·spec 준수 패스 포함)와 PR 본문 템플릿을 승인받아 설치한다
argument-hint: "[추가로 리뷰할 기준 — 비워 두면 저장소를 훑어 초안을 만듦]"
---

저장소에 Baton 리뷰 설정을 설치하거나 갱신한다. 먼저 `baton:baton` 스킬을 불러 승인 규칙을 따른다. 템플릿은 `baton` 스킬 폴더의 `templates/review/`에 있다: `templates/review/REVIEW.md`, `templates/review/pull_request_template.md`.

추가 요청: $ARGUMENTS

Baton은 리뷰를 직접 실행하지 않는다. Claude Code의 `/code-review`와 관리형 Code Review가 저장소 루트의 `REVIEW.md`를 자동으로 읽는다. 이 명령은 그 `REVIEW.md`에 저장소별 리뷰 기준과 **intent·spec 준수 패스**를 넣어, 리뷰가 PR이 출발한 intent·spec·plan과 코드의 어긋남을 지적하게 한다. 승인 전에는 아무 파일도 쓰지 않는다.

1. **기존 설정 읽기**: 다음을 읽는다. 없는 파일은 없다고 적는다.
   - 루트 `REVIEW.md`, `.github/pull_request_template.md`, `CLAUDE.md`
   - `.claude/settings.json`의 `permissions.ask` / `permissions.deny`, `.claude/hooks/guard-rules.txt`
2. **저장소 훑기**: 템플릿의 저장소별 자리(`<!-- baton:fill important -->`, `<!-- baton:fill always-check -->`, `<!-- baton:fill skip -->`)를 채울 근거를 찾는다. 항목마다 근거 파일 경로를 적는다.
   - **important** (이 저장소에서 Important란): 데이터 손실, 운영 설정·배포 변경, 공개 API·CLI 출력 형식이 깨지는 것, 테스트 없이 바뀐 핵심 로직 등. CLAUDE.md와 코드 구조에서 무엇이 핵심인지 찾는다.
   - **always-check** (항상 확인할 것): CLAUDE.md의 금지 사항과 규칙, guard 규칙이 보호하는 경로와 명령(마이그레이션, 배포 설정, `.env`), `CONTRIBUTING.md` 같은 기존 리뷰 기준.
   - **skip** (보고하지 않을 것): 린터·포매터·타입 검사가 이미 잡는 것(설정 파일로 확인), 생성된 파일, vendor 폴더, lock 파일.
   - 추가 요청이 있으면 알맞은 항목에 넣는다.
3. **초안 보여 주기**:
   - **`REVIEW.md`가 없으면**: 템플릿의 `baton:fill` 주석 자리를 채운 전문을 보여 준다. 항목마다 근거 파일을 함께 보여 준다. 채운 뒤 주석은 지운다. 근거를 찾지 못한 항목은 제목을 지우지 말고 "해당 없음 (<찾아본 곳>)" 한 줄을 적은 뒤, 초안에서 그 항목을 따로 알려 사용자가 채우거나 그대로 둘지 정하게 한다. 고정 문구(패스와 지적 형식, `## intent·spec 준수 패스` 섹션)는 바꾸지 않는다.
   - **`REVIEW.md`가 있으면**: 새로 쓰지 않는다. 사용자가 쓴 내용은 그대로 두고, 덧붙일 차이만 보여 준다.
     - `## intent·spec 준수 패스` 제목이 없으면 템플릿의 그 섹션을 통째로 끝에 덧붙인다.
     - 패스 태그(`[준수]` 등)나 Nit 상한이 없으면 템플릿의 "패스와 지적 형식"을 덧붙일지 묻는다.
     - 기존 내용과 겹치거나 충돌하는 곳이 있으면 고치지 말고 표로 알린다.
   - **PR 템플릿**: GitHub 저장소일 때만 다룬다(`git remote get-url origin` 결과에 `github.com`이 들어 있을 때).
     - `.github/pull_request_template.md`가 없으면 템플릿 그대로 만든다.
     - 있으면 `## Baton` 제목이 없을 때만 템플릿의 `## Baton` 블록을 덧붙인다.
     - GitHub가 아니거나 `origin`이 없으면 PR 템플릿은 만들지 않는다. "PR 템플릿은 GitHub 저장소에만 설치합니다 (origin: <값 또는 없음>)"라고 한 줄로 알린다.
4. **승인 후 설치**: 승인을 묻는다. 수정 요청이 오면 반영하고 3부터 다시 한다. 승인되면 파일을 쓰고, `chore: review 설치` 메시지로 그 파일들만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
5. **안내**:
   - `REVIEW.md`는 기본 브랜치에 들어간 뒤부터 적용된다. 리뷰는 PR 쪽 사본이 아니라 base(기본) 브랜치의 `REVIEW.md`를 읽는다. 로컬 `/code-review`는 `origin`에서 마지막으로 fetch한 기본 브랜치 사본을 읽는다.
   - 리뷰는 `/code-review <PR 번호>`로 한다. PR에 코멘트로 남기려면 `--comment`를 붙인다. Claude Code 2.1.333 이상이 필요하다. 그보다 낮은 버전이면 리뷰를 시킬 때 "REVIEW.md를 읽고 그 지침대로 리뷰해 줘"라고 직접 말해야 한다.
   - 관리형 Code Review에서 `REVIEW.md`의 `@` 포함을 쓰려면 기본 브랜치를 보호해야 한다. Baton 템플릿은 `@` 포함을 쓰지 않는다.
   - PR을 만들 때 본문의 `Intent:` / `Spec:` / `Plan:` 줄을 채운다. 이 줄이 있어야 준수 패스가 문서를 확실히 찾는다.
