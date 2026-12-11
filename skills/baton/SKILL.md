---
name: baton
description: Use when starting new work in a repository that uses Baton (an intent/ folder exists, or the user mentions intent.md, spec, plan, /baton:intent, /baton:spec, /baton:plan, or "바톤") — a new idea, feature, bug fix, ticket, or production incident — and before writing a spec, a plan, or code for it. 새 기능·수정·장애 대응을 시작할 때, intent/spec/plan 문서를 다룰 때.
---

# Baton

일을 단계에서 단계로 **커밋된 산출물**로 넘긴다: intent → spec → plan → 코드.
단계의 순서와 승인 지점, 산출물 위치는 이 스킬이 정하고, 각 단계를 실제로 진행하는 방법은 superpowers 스킬을 따른다.

**핵심 원칙:** 다음 단계는 이전 단계의 *승인된* 산출물 파일을 읽고 시작한다. 승인되지 않은 산출물 위에 다음 산출물을 쌓지 않는다.

## 산출물 위치 (superpowers 기본 경로보다 우선)

이 저장소에서 Baton 산출물 위치는 사용자가 정한 위치다. superpowers 스킬이 `docs/superpowers/...`를 기본값으로 안내해도 아래 경로에 저장한다.

| 산출물 | 경로 | 템플릿 |
|---|---|---|
| intent | `intent/YYYY-MM-DD-<이름>.md` | `templates/intent.md` |
| spec | `docs/specs/YYYY-MM-DD-<이름>-design.md` | `templates/spec.md` |
| plan | `docs/plans/YYYY-MM-DD-<이름>.md` | `templates/plan.md` |
| 교훈 | `docs/lessons.md` (항목 추가) | — |

- `<이름>`은 intent에서 정한 kebab-case 이름을 spec과 plan에서도 그대로 쓴다.
- spec과 plan 머리에는 출발 intent 경로를 적는다 (`Intent: intent/...`).
- 템플릿은 이 스킬 폴더의 `templates/`에 있다.

## 단계와 승인 지점

| 단계 | 산출물 | 진행 방법 (superpowers) | 다음으로 넘어가는 조건 |
|---|---|---|---|
| Plan | intent | brainstorming 앞부분: 문제, 대상, 성공 기준, 하지 않을 것, 제약 | 사용자가 intent를 승인 → `Status: approved` |
| Design | spec | brainstorming 뒷부분: 접근법 2~3개 → 사용자 선택 → 설계 문서 | 사용자가 spec 승인 → `Status: approved`, intent의 열린 질문에 모두 답함 |
| Build | plan, 코드 | writing-plans → subagent-driven-development 또는 executing-plans, using-git-worktrees | plan 승인(`Status: approved`, intent는 `building`) 후에만 코드 작성 |
| Test | 실행 증거 | test-driven-development, verification-before-completion, systematic-debugging | 테스트·빌드를 실제로 실행한 출력 |
| Deploy | PR, 리뷰, 머지 | requesting-code-review, receiving-code-review, finishing-a-development-branch. PR 본문에 `Intent:` / `Spec:` / `Plan:` 줄을 적고, 리뷰는 `/code-review`(`REVIEW.md`의 intent·spec 준수 패스 적용, 설치는 `/baton:review`)로 한다. `[준수]` 지적은 receiving-code-review로 판단하고, 문서를 고치기로 하면 spec 변경 이력에 남기고 다시 승인받는다 | 사용자가 머지·배포 승인 → intent `Status: done` |
| Maintain | 새 intent, lessons | systematic-debugging → 큰 문제는 새 intent로 Plan에 되돌림 | 재발 방지 장치(테스트, `/baton:guard` 규칙, 문서) 추가 |

intent Status 흐름: `draft → approved → building → done` (중단 시 `dropped`). spec과 plan은 `draft → approved`.

## 시작할 때 판단

1. **승인된 intent가 있나?** 없으면 Plan부터. `/baton:intent` 절차를 따른다.
2. **있다면 승인된 spec이 있나?** 없으면 그 intent를 읽고 Design부터. `/baton:spec` 절차를 따른다.
3. **spec이 있다면 승인된 plan이 있나?** 없으면 writing-plans로 plan부터. `/baton:plan` 절차를 따른다.
4. 사용자가 "그냥 고쳐 줘"처럼 단계를 건너뛰라고 명시하면 따르되, 어떤 단계를 건너뛰었는지 한 줄로 말한다.

**작은 변경** (오타, 한 줄 설정, 명백한 버그 한 곳): intent와 spec을 각각 몇 줄로 짧게 쓰거나, 사용자가 원하면 생략한다. 생략해도 테스트와 검증 단계는 생략하지 않는다.

## 장애·티켓에서 시작할 때

intent의 `Source`에 출발점(장애, 티켓 번호, 알림)을 적고, 문제 항목에는 관찰된 사실(증상, 시각, 영향 범위)만 적는다. 원인 추정은 열린 질문으로 남긴다.

## superpowers가 없을 때

superpowers 스킬을 찾을 수 없으면 사용자에게 한 줄로 알리고, 같은 산출물과 승인 지점을 지키며 직접 진행한다.

## 자주 하는 실수

| 실수 | 바로잡기 |
|---|---|
| spec을 `docs/superpowers/specs/`에 저장 | 이 스킬의 경로 표가 우선한다: `docs/specs/` |
| 사용자가 "좋아요"라고 한 아이디어를 승인된 intent로 취급 | 승인은 파일에 대해 받는다. intent 파일을 보여 주고 승인받은 뒤 Status를 바꾼다 |
| intent에 해결책(구현 방법)을 적음 | intent는 문제와 원하는 결과만. 방법은 spec의 접근법 항목으로 |
| plan에 intent·spec 경로를 빼먹음 | 머리말의 `Spec:`, `Intent:` 줄은 필수 |
| 완료 후 intent Status를 그대로 둠 | 머지·배포가 끝나면 `done`으로 바꿔 커밋 |
| PR 본문에 `Intent:` 줄을 빼먹음 | PR 템플릿의 `## Baton` 블록을 채운다. intent 없는 작은 변경이면 `Intent: 없음 (작은 변경)` |
