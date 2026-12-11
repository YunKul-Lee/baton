# Baton

일을 단계에서 단계로 **커밋된 산출물**로 넘기는 Claude Code 플러그인입니다: intent → spec → plan → 코드.

- **단계 구조**: Anthropic의 [AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook)을 따릅니다. 6단계(Plan, Design, Build, Test, Deploy, Maintain)와 단계별 산출물로 구성됩니다.
- **단계 진행 방식**: [superpowers](https://github.com/obra/superpowers) 스킬을 사용합니다(brainstorming, writing-plans, TDD, 검증, 코드 리뷰 등).

Baton이 정하는 것은 **단계 순서, 승인 지점, 산출물 위치**입니다. 각 단계를 실제로 진행하는 일은 superpowers에 맡깁니다.

## 설치

superpowers가 먼저 설치되어 있어야 합니다.

```
/plugin marketplace add yunkul-lee/baton
/plugin install baton@yunkul-lee
```

## 사용법

| 하고 싶은 일 | 방법 |
|---|---|
| 새 아이디어, 티켓, 장애를 intent로 정리 | `/baton:intent <설명>` (비워 두면 대화로 시작) |
| 승인된 intent로 설계 | `/baton:spec [intent 경로·이름]` — brainstorming으로 진행 |
| 승인된 spec으로 계획 | `/baton:plan [spec 경로·이름]` — writing-plans로 작성, 승인 후 실행 방법 선택 |
| 위험한 작업에 승인 규칙 설치 | `/baton:guard [추가로 막을 작업]` — 저장소를 훑어 ask/deny 규칙 초안 → 승인 → `.claude/`에 설치 |
| PR 리뷰가 intent·spec을 보게 하기 | `/baton:review [추가 리뷰 기준]` — 저장소를 훑어 `REVIEW.md`(intent·spec 준수 패스 포함)와 PR 본문 템플릿 초안 → 승인 → 설치. 리뷰는 `/code-review <PR>`로 |

`baton` 스킬은 저장소에 `intent/` 폴더가 있거나 intent, spec, plan을 언급하면 자동으로 적용됩니다.

## 핵심 원칙

1. **문서가 먼저, 코드는 나중.** 단계마다 산출물을 커밋하고, 다음 단계는 그 파일을 읽고 시작합니다. 커밋 기록이 곧 의사결정 기록입니다.
2. **사람은 판단, Claude는 작성.** 초안은 Claude가 쓰고, 승인과 우선순위 결정은 사람이 합니다. 승인 전에는 다음 단계로 넘어가지 않습니다.
3. **지시보다 장치.** 반드시 지켜야 하는 규칙은 테스트, hook, CI로 강제합니다.
4. **증거로 완료.** 테스트, 빌드, 스크린샷 결과로 완료를 확인합니다.
5. **필요한 만큼만.** 전제 조건이 없는 플레이부터 시작하고, 필요가 생기면 다음 플레이를 붙입니다.

## 단계와 산출물

| 단계 | 산출물 | superpowers 스킬 | 사람이 하는 일 |
|---|---|---|---|
| Plan | `intent/YYYY-MM-DD-<이름>.md` | brainstorming (앞부분) | intent 수정 후 승인 |
| Design | `docs/specs/YYYY-MM-DD-<이름>-design.md` | brainstorming (뒷부분) | 접근법 선택, spec 승인 |
| Build | `docs/plans/YYYY-MM-DD-<이름>.md`, 코드 | writing-plans, subagent-driven-development / executing-plans, using-git-worktrees | plan 승인 |
| Test | 테스트·빌드 실행 결과 | test-driven-development, verification-before-completion, systematic-debugging | 결과 확인 |
| Deploy | 리뷰, 머지 | requesting-code-review, receiving-code-review, finishing-a-development-branch | 머지·배포 승인 |
| Maintain | 새 intent, `docs/lessons.md` | systematic-debugging → 다시 Plan | 우선순위 결정 |

intent Status: `draft → approved → building → done` (중단 시 `dropped`). spec과 plan Status: `draft → approved`. plan이 승인되면 intent는 `building`이 됩니다.

## Baton을 쓰는 저장소의 구조

```
<repo>/
├── CLAUDE.md                     # 빌드·테스트 명령, 구조, 금지 사항
├── REVIEW.md                     # 리뷰 기준, intent·spec 준수 패스 (/baton:review)
├── .github/pull_request_template.md  # PR 본문의 Intent:/Spec:/Plan: 줄
├── intent/
├── docs/
│   ├── specs/
│   ├── plans/
│   └── lessons.md
└── .claude/
    ├── settings.json             # 권한(ask/deny 규칙), hook 등록
    ├── hooks/                    # guard.sh, guard-rules.txt (정규식 규칙이 있을 때만)
    └── skills/<정책명>/SKILL.md   # 반복되는 프로젝트 규칙
```

## 적용 순서

**새 프로젝트**: intent → spec(기술 스택 결정) → plan의 첫 작업을 "프로젝트 뼈대 + 한 줄 테스트·빌드 명령 + CLAUDE.md"로 잡은 뒤 단계대로 진행합니다.

**기존 운영 시스템**:
1. CLAUDE.md — `/init`으로 만든 뒤, 코드를 읽으면 알 수 있는 내용은 지우고 코드에 없는 규칙만 남깁니다.
2. 피드백 루프 — 테스트와 빌드를 한 줄 명령으로 만듭니다. 테스트가 없는 영역은 현재 동작을 고정하는 테스트부터 추가합니다.
3. 승인 규칙 — 사람이 반드시 확인해야 하는 작업(운영 DB, 마이그레이션, 배포 설정, 비밀 값)을 `/baton:guard`로 막습니다. 기본은 Claude Code 내장 권한 규칙이고, 정규식이 필요한 규칙만 hook으로 설치합니다. 실수 방지 장치이며 보안 경계는 아닙니다.
4. 작은 버그 하나를 intent → spec → plan 순서로 끝까지 처리해 봅니다.
5. 반복되는 리뷰 지적을 `.claude/skills/`로 옮깁니다.
6. `/baton:review`로 `REVIEW.md`를 설치해 PR 리뷰가 intent·spec과 코드의 어긋남을 보게 하고, Maintain 루프를 붙입니다.

## 릴리스

버전은 `.claude-plugin/plugin.json`의 `version` 한 곳에서만 관리합니다. `marketplace.json`에는 버전을 적지 않습니다.

1. 변경 사항을 커밋합니다.
2. `plugin.json`의 `version`을 올립니다. 기능 추가는 `0.x.0`, 수정은 `0.x.y`를 올립니다.
3. `bash tests/guard_test.sh`, `bash tests/review_template_test.sh`, `claude plugin validate .`로 검증하고 푸시합니다.

버전을 올리지 않으면 이미 설치한 쪽에서는 변경 사항을 받지 않습니다.

## 로드맵

- [x] v0.1 — `baton` 스킬, 산출물 템플릿, `/baton:intent`
- [x] v0.2 — `/baton:spec`, `/baton:plan` 명령
- [x] v0.3 — 승인 규칙 설치 (`/baton:guard`)
- [x] v0.4 — `REVIEW.md` 템플릿과 PR 리뷰 연동 (`/baton:review`)
- [ ] Maintain: 장애 → intent 자동 생성, lessons 정리

팀으로 확장할 때 추가할 것(비엔지니어의 intent 작성, 정책 스킬, CI eval, CI/CD 연동, 지표 기반 Maintain)은 플레이북의 해당 플레이를 참고합니다.

## 참고

- [The AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) — Louis Claxton, Anthropic, 2026-08-21
- [Anthropic Academy: The AI-native SDLC playbook](https://academy.claude.com/courses/ai-native-sdlc-playbook)
- [superpowers](https://github.com/obra/superpowers) — Jesse Vincent
