# pr-review 설계

Intent: intent/2026-12-11-pr-review.md · Status: approved

## 의도와 이유

Baton은 intent → spec → plan을 승인받아 넘기지만, 마지막 관문인 PR 리뷰는 그 문서를 모른다. 리뷰가 코드만 보면 spec과 다르게 구현되거나 intent의 "하지 않을 것"을 어긴 PR이 그대로 통과한다. 리뷰를 맡은 Claude가 PR이 출발한 intent·spec·plan을 찾아 읽고 어긋남을 근거 문장과 함께 지적하도록, 저장소마다 `REVIEW.md`를 승인받아 설치하는 `/baton:review`를 만든다. 리뷰 자체는 Claude Code의 기존 리뷰(`/code-review`, 관리형 Code Review)가 한다.

## 목표 / 비목표 / 실패로 볼 것

목표

- `/baton:review`가 저장소를 훑어 `REVIEW.md` 초안과 PR 본문 템플릿을 만들고, 승인받아 설치하고 커밋한다.
- `REVIEW.md`에는 저장소별 리뷰 기준과 함께 **intent·spec 준수 패스**가 들어간다. 이 패스는 PR의 intent·spec·plan을 찾아 읽고, 어긋남을 Important로 지적하며 근거 문장을 인용한다.
- PR 본문에 `Intent:` / `Spec:` / `Plan:` 줄이 들어가도록 PR 본문 템플릿과 `baton` 스킬의 Deploy 안내를 갱신한다.

비목표

- 리뷰 도구를 새로 만들기. 리뷰를 실행하는 것은 `/code-review`나 관리형 Code Review다.
- CI(GitHub Actions 등)로 PR마다 자동 리뷰를 돌리는 설정.
- 반복 리뷰 지적을 모아 `.claude/skills/`로 옮기는 일.
- GitHub 외 호스팅 지원.
- 리뷰 결과로 PR을 승인하거나 막는 일. 지적은 정보이고, 머지 판단은 사람이 한다.

실패로 볼 것

- spec과 다른 동작이나 intent의 "하지 않을 것" 위반이 있는 PR을 리뷰했는데 지적이 없거나, 근거 문장 없이 지적한다.
- 문서와 맞는 PR에 준수 지적을 한다. 문서가 언급하지 않는 부분을 "문서에 없다"는 이유로 지적하는 것도 포함한다.
- intent가 없는 작은 PR마다 "intent 없음"을 지적으로 낸다.
- `/baton:review`가 사용자 승인 없이 기존 `REVIEW.md`나 PR 템플릿 내용을 지운다.

## 제약

- Claude Code 리뷰의 `REVIEW.md` 동작을 따른다 ([Customize Code Review](https://code.claude.com/docs/en/code-review-customize), [/code-review](https://code.claude.com/docs/en/code-review-local)).
  - 저장소 루트의 `REVIEW.md`를 자동으로 읽는다. 형식은 자유 Markdown이고, 지적 등급은 Important와 Nit이다.
  - 읽는 것은 PR의 base 브랜치(기본 브랜치) 사본이다. PR 안에서 고친 `REVIEW.md`는 그 PR 리뷰에 쓰이지 않는다. 그래서 설치한 `REVIEW.md`는 기본 브랜치에 머지된 뒤부터 적용된다.
  - 로컬 `/code-review`는 `origin` 원격의 기본 브랜치에서 마지막으로 fetch한 루트 `REVIEW.md`를 읽는다. Claude Code 2.1.333 이상이 필요하다.
  - `@파일` 포함은 루트에 있는 파일만, 최대 8개, 합쳐서 150,000바이트 이하다. 관리형 Code Review는 기본 브랜치가 보호되어 있을 때만 포함을 적용한다. 그래서 준수 패스는 `@` 포함에 기대지 않고, `REVIEW.md` 본문에 직접 적는다.
- 리뷰어가 PR 본문을 받는지와 저장소의 다른 파일(intent·spec)을 읽을 수 있는지는 문서에 분명하지 않다. 성공 확인을 실제 리뷰 실행으로 하고, 읽지 못하면 그 결과를 spec 변경 이력에 남기고 다시 설계한다.
- 플레이북의 "AI in the PR review loop" 플레이를 따른다: 지적을 패스(버그, 보안, 준수)별로 나누고 Nit은 개수를 제한한다.

## 접근법

| | 방식 | 장점 | 단점 |
|---|---|---|---|
| A | 템플릿만 제공 (`REVIEW.md`, PR 본문 템플릿, README 안내) | 가장 작음 | 저장소별 기준을 채우는 일이 사용자에게 떠넘겨지고, 결국 기본값 그대로 쓰게 됨 |
| B | 리뷰 실행 명령 (`/baton:review <PR>`이 intent·spec을 찾아 리뷰 서브에이전트에 넘김) | `REVIEW.md` 지원과 무관하게 동작 | 사실상 리뷰 도구를 새로 만드는 셈이어서 intent의 "하지 않을 것"과 충돌하고, `/code-review`·관리형 Code Review와 따로 논다 |
| C | 설치 명령 + 템플릿 (`/baton:review`가 저장소를 훑어 `REVIEW.md`와 PR 템플릿을 승인받아 설치) | `/baton:guard`와 같은 사용 방식이고, 리뷰는 기존 도구에 맡기면서 저장소별 기준도 채움 | 리뷰 품질이 기존 도구가 `REVIEW.md`를 얼마나 따르는지에 달림 |

**선택: C.** 리뷰는 기존 도구가 하고, Baton은 그 도구가 읽는 `REVIEW.md`에 intent·spec 준수 패스를 넣는다. 기존 도구에 달려 있다는 단점은 성공 확인을 실제 리뷰 실행으로 하는 것으로 다룬다.

## 결정된 설계

### 구성 요소

Baton 저장소

| 파일 | 역할 |
|---|---|
| `commands/review.md` | `/baton:review` 명령 절차 |
| `skills/baton/templates/review/REVIEW.md` | `REVIEW.md` 템플릿: 공통 부분(준수 패스, 지적 형식)과 저장소별로 채울 자리 |
| `skills/baton/templates/review/pull_request_template.md` | PR 본문 템플릿: `Intent:` / `Spec:` / `Plan:` 줄 |
| `skills/baton/SKILL.md` | Deploy 단계 안내 갱신: PR 본문에 세 줄을 적고, 리뷰는 `/code-review`로 |
| `README.md` | 사용법 표에 `/baton:review` 추가, 로드맵 항목 체크 |

설치 대상 저장소

| 파일 | 역할 |
|---|---|
| `REVIEW.md` (루트) | 리뷰 기준과 준수 패스 |
| `.github/pull_request_template.md` | PR 본문 템플릿 (없을 때 만들고, 있으면 Baton 블록만 덧붙임) |

### `REVIEW.md` 템플릿 구조

1. **패스와 지적 형식**: 지적마다 패스 태그(`[버그]`, `[보안]`, `[준수]`)를 붙인다. Nit은 리뷰당 최대 5개이고, 나머지는 개수만 적는다.
2. **이 저장소에서 Important란** (저장소별): 예) 데이터 손실, 운영 설정 변경, 공개 API 깨짐.
3. **항상 확인할 것** (저장소별): CLAUDE.md의 금지 사항, guard 규칙이 보호하는 경로(마이그레이션, 배포 설정, `.env`) 같은 민감 영역.
4. **보고하지 않을 것** (저장소별): 린터·포매터가 잡는 것, 생성된 파일 등.
5. **intent·spec 준수 패스** (공통, 고정 문구):
   - **문서 찾기**: 다음 순서로 찾는다.
     1. PR 본문의 `Intent:` / `Spec:` / `Plan:` 줄.
     2. 없으면 PR이 바꾼 `intent/`, `docs/specs/`, `docs/plans/` 파일.
     3. 그것도 없으면 브랜치 이름에 들어 있는 `<이름>`과 같은 이름의 intent·spec·plan. 로컬에서 PR 없이 브랜치를 리뷰할 때를 위한 단계다.
     4. 셋 다 없으면 준수 패스를 건너뛰고, 요약에 "연결된 intent 없음 — 준수 패스 생략" 한 줄만 적는다. 이것은 지적으로 세지 않는다.
   - 문서는 PR의 head 사본을 읽는다. 문서의 `Status`가 `approved`(intent는 `building`·`done` 포함)가 아니면 요약에 적는다.
   - **확인할 것**: intent의 "원하는 결과"와 성공 확인 방법이 구현되었는가. intent의 "제약", "하지 않을 것"과 spec의 "비목표", "실패로 볼 것"을 어기지 않는가. spec의 "결정된 설계"(구성 요소, 인터페이스, 데이터 흐름, 오류 처리)와 코드가 같은가. plan의 작업 중 빠진 것이 있는가.
   - **지적 형식**: 어긋남은 Important로 지적하고 `[준수]` 태그를 붙인다. 근거 문서 경로와 해당 문장을 인용한다. 리뷰어는 어느 쪽을 고칠지 정하지 않고 두 선택지를 적는다: "코드를 문서에 맞춘다" 또는 "문서를 고친다 (spec 변경 이력에 남기고 다시 승인)".
   - **지적하지 않을 것**: 문서가 언급하지 않는 세부 구현. 문서가 "빌더에게 맡긴 것"으로 둔 부분.

### PR 본문 템플릿

```markdown
## 변경 요약

## Baton
Intent: intent/YYYY-MM-DD-<이름>.md
Spec: docs/specs/YYYY-MM-DD-<이름>-design.md
Plan: docs/plans/YYYY-MM-DD-<이름>.md
<!-- intent 없이 만든 작은 변경이면 세 줄을 지우고 "Intent: 없음 (작은 변경)"이라고 적는다 -->

## 검증
<!-- 실행한 테스트·빌드 명령과 결과 -->
```

### `/baton:review` 절차

1. **기존 설정 읽기**: 루트 `REVIEW.md`, `.github/pull_request_template.md`, `CLAUDE.md`, `.claude/settings.json`의 guard 규칙, `.claude/hooks/guard-rules.txt`를 읽는다.
2. **저장소 훑기**: 저장소별 자리를 채울 근거를 찾는다. 근거 파일 경로를 함께 적는다.
   - CLAUDE.md의 금지 사항과 규칙.
   - guard 규칙이 보호하는 경로와 명령.
   - 린터·포매터 설정(무엇을 "보고하지 않을 것"에 넣을지).
   - 생성 파일, vendor 폴더.
   - `CONTRIBUTING.md` 같은 기존 리뷰 기준.
3. **초안 보여 주기**: 템플릿에 저장소별 내용을 채운 `REVIEW.md` 전문과 PR 템플릿을 보여 준다. 이미 `REVIEW.md`가 있으면 새로 쓰지 않고, 빠진 부분(준수 패스 등)을 덧붙이는 차이로 보여 준다. 사용자가 쓴 내용은 승인 없이 지우지 않는다.
4. **승인 후 설치**: 파일을 쓰고 `chore: review 설치` 메시지로 그 파일들만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
5. **안내**:
   - `REVIEW.md`는 기본 브랜치에 들어간 뒤부터 적용된다.
   - 관리형 Code Review에서 `@` 포함을 쓰려면 기본 브랜치를 보호해야 한다.
   - 리뷰는 `/code-review <PR 번호>`로 하고, PR에 코멘트로 남기려면 `--comment`를 붙인다. Claude Code 2.1.333 이상이 필요하다.

### 오류 처리

- `origin`이 GitHub가 아니거나 원격이 없으면 `REVIEW.md`만 설치하고 PR 템플릿은 만들지 않는다. 그 이유를 한 줄로 알린다.
- Claude Code가 2.1.333보다 낮아 `/code-review`가 `REVIEW.md`를 읽지 않으면, 리뷰를 시킬 때 `REVIEW.md`를 읽으라고 직접 말하라고 안내한다.

### `baton` 스킬 갱신

- Deploy 행: PR 본문에 `Intent:` / `Spec:` / `Plan:` 줄을 적는다. 리뷰는 `/code-review`(`REVIEW.md` 적용)로 하고, `[준수]` 지적은 receiving-code-review로 판단한다. 문서를 고치기로 하면 spec의 변경 이력에 남긴다.
- 자주 하는 실수 표에 "PR 본문에 Intent 줄을 빼먹음"을 추가한다.

### 성공 확인

- 예시 저장소(로컬 bare 저장소를 `origin`으로 둔다)에서 `/baton:review`로 설치하고 기본 브랜치에 커밋한다. 승인된 intent·spec을 둔다.
- 일부러 어긋나는 브랜치를 만든다: spec과 다른 동작 하나, intent의 "하지 않을 것"을 어기는 변경 하나. `/code-review`로 리뷰하면 두 가지 모두 `[준수]` Important로 지적되고, 근거 문장이 인용된다.
- 문서와 맞는 브랜치를 리뷰하면 `[준수]` 지적이 없다.
- intent가 없는 작은 변경 브랜치를 리뷰하면 "준수 패스 생략" 한 줄만 나오고 지적은 없다.
- 리뷰어가 intent·spec 파일을 읽지 못해 실패하면 원인을 적고, spec 변경 이력에 남긴 뒤 설계를 다시 본다.

## 빌더에게 맡긴 것

- `REVIEW.md` 템플릿과 PR 템플릿의 정확한 문구. 단, 준수 패스의 문서 찾기 순서와 지적 형식은 위 설계대로 둔다.
- 예시 저장소의 내용(어떤 기능과 intent·spec을 둘지).
- 템플릿 구조를 검사하는 자동 테스트를 둘지 여부. 둔다면 `tests/` 아래에 두고 `bash tests/...`로 실행한다. 예: 준수 패스 문구 존재, 150,000바이트 이하.

## intent의 열린 질문에 대한 답

- [x] **PR과 intent·spec을 어떻게 연결할까?** 1순위는 PR 본문의 `Intent:` / `Spec:` / `Plan:` 줄이다. 없으면 PR이 바꾼 `intent/`·`docs/specs/`·`docs/plans/` 파일, 그다음 브랜치 이름의 `<이름>`으로 찾는다. 셋 다 없으면 준수 패스를 건너뛴다. PR 본문 템플릿과 `baton` 스킬 Deploy 안내로 1순위 줄을 채우게 한다.
- [x] **`REVIEW.md`에는 무엇을 적을까? 형식·위치는?** 저장소 루트에 자유 Markdown으로 둔다. Claude Code 리뷰가 자동으로 읽고, 기본 브랜치 사본만 쓴다. 공통 준수 패스와 저장소별 기준(Important 정의, 항상 확인할 것, 보고하지 않을 것, Nit 상한)을 적는다. 준수 패스는 `@` 포함 없이 본문에 직접 적는다.
- [x] **리뷰를 시작하는 방법은?** 설치 명령 `/baton:review`를 새로 둔다(접근법 C). 리뷰 실행은 기존 `/code-review <PR>`나 관리형 Code Review가 한다.
- [x] **intent·spec 없이 만든 작은 변경 PR은?** 준수 패스를 건너뛰고 요약에 "연결된 intent 없음 — 준수 패스 생략" 한 줄만 적는다. 지적으로 세지 않는다. PR 본문에는 "Intent: 없음 (작은 변경)"이라고 적을 수 있다.
- [x] **어긋남은 코드를 고칠 일인가, spec을 고칠 일인가?** 리뷰어는 정하지 않는다. `[준수]` Important로 근거 문장과 함께 지적하고 두 선택지를 적는다. 사람이 정하고, 문서를 고치기로 하면 spec 변경 이력에 남기고 다시 승인받는다.
