---
description: 승인된 spec으로 구현 계획을 작성하고 승인받아 커밋한다 (Baton Build 단계 시작)
argument-hint: "[spec 파일 경로 또는 이름 — 비워 두면 plan이 없는 승인된 spec에서 고름]"
---

Baton의 Build 단계 중 plan 작성을 진행한다. 먼저 `baton:baton` 스킬을 불러 산출물 위치와 승인 규칙을 따른다.

대상: $ARGUMENTS

1. **spec 고르기**: 대상이 주어지면 `docs/specs/`에서 그 경로나 이름에 맞는 파일을 찾는다. 비어 있으면 `Status: approved`인 spec 중 같은 `<이름>`의 plan이 `docs/plans/`에 없는 것을 찾는다. 하나면 그것을 쓰고, 여럿이면 목록을 보여 주고 고르게 한다. 하나도 없으면 `/baton:spec`을 안내하고 멈춘다.
2. **승인 확인**: 고른 spec이 `Status: approved`가 아니면 plan을 쓰지 않는다. 현재 Status를 알려 주고, spec을 먼저 승인받을지 묻고 멈춘다.
3. **기존 plan 확인**: `docs/plans/`에 같은 `<이름>`의 plan이 있으면 새로 만들지 말고 그 파일을 이어서 다듬을지 묻는다.
4. **계획 작성**: spec과 머리말의 intent를 읽고 superpowers의 writing-plans를 따른다. 저장 위치와 머리말은 `baton` 스킬 폴더의 `templates/plan.md`를 따른다.
   - 파일: `docs/plans/YYYY-MM-DD-<이름>.md`. 날짜는 오늘, `<이름>`은 spec과 같게 둔다.
   - 머리말에 `Spec:`과 `Intent:` 경로를 적고 `Status: draft`로 둔다.
   - 작업마다 건드릴 파일과 확인 명령(테스트, 빌드)을 적는다. 확인 명령이 없는 작업은 쪼개거나 확인 방법을 먼저 만드는 작업을 앞에 둔다.
   - 저장소에 한 줄 테스트·빌드 명령이나 CLAUDE.md가 없으면 첫 작업을 "프로젝트 뼈대 + 한 줄 테스트·빌드 명령 + CLAUDE.md"로 잡는다.
   - spec의 "빌더에게 맡긴 것"은 해당 작업 안에서 정하도록 적고, spec에서 정한 설계를 바꾸는 작업은 넣지 않는다. 바꿔야 한다면 spec을 고칠지 사용자에게 묻는다.
5. **승인 받기**: 파일 경로와 핵심 내용(작업 개수, 확인 명령 목록, 위험 한 줄)을 보여 주고 승인을 묻는다. 수정 요청이 오면 반영하고 다시 묻는다.
6. **커밋**: 승인되면 plan을 `Status: approved`로, intent를 `Status: building`으로 바꾸고 `plan: <이름>` 메시지로 그 두 파일만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
7. **다음 단계 안내**: 실행 방법을 한 줄로 묻고 멈춘다: "subagent-driven-development(추천) 또는 executing-plans 중 어느 쪽으로 구현을 시작할까요? 필요하면 using-git-worktrees로 작업 공간을 먼저 나눕니다."
