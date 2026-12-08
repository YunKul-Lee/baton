---
description: 승인된 intent로 spec을 설계하고 승인받아 커밋한다 (Baton Design 단계)
argument-hint: "[intent 파일 경로 또는 이름 — 비워 두면 spec이 없는 승인된 intent에서 고름]"
---

Baton의 Design 단계를 진행한다. 먼저 `baton:baton` 스킬을 불러 산출물 위치와 승인 규칙을 따른다.

대상: $ARGUMENTS

1. **intent 고르기**: 대상이 주어지면 `intent/`에서 그 경로나 이름에 맞는 파일을 찾는다. 비어 있으면 `Status: approved`인 intent 중 같은 `<이름>`의 spec이 `docs/specs/`에 없는 것을 찾는다. 하나면 그것을 쓰고, 여럿이면 목록을 보여 주고 고르게 한다. 하나도 없으면 `/baton:intent`를 안내하고 멈춘다.
2. **승인 확인**: 고른 intent가 `Status: approved`가 아니면 spec을 쓰지 않는다. 현재 Status를 알려 주고, intent를 먼저 승인받을지 묻고 멈춘다.
3. **기존 spec 확인**: `docs/specs/`에 같은 `<이름>`의 spec이 있으면 새로 만들지 말고 그 파일을 이어서 다듬을지 묻는다.
4. **설계 대화**: intent를 읽고, 관련 코드와 문서를 살핀 뒤 superpowers의 brainstorming 뒷부분을 따른다.
   - intent의 열린 질문부터 한 번에 하나씩 답을 정한다. 코드를 읽어 답할 수 있는 질문은 묻지 않고 근거와 함께 답을 적는다.
   - 접근법 2~3개를 장단점과 함께 제시하고, 추천안을 밝힌 뒤 사용자가 고르게 한다.
   - 고른 접근법으로 구성 요소, 데이터 흐름, 인터페이스, 오류 처리를 정한다. 섹션 단위로 보여 주고 확인받는다.
   - intent의 문제와 원하는 결과를 바꾸는 이야기가 나오면 spec에 섞지 말고, intent를 고칠지 사용자에게 묻는다.
5. **초안 작성**: `baton` 스킬 폴더의 `templates/spec.md`를 따라 `docs/specs/YYYY-MM-DD-<이름>-design.md`를 만든다. 날짜는 오늘, `<이름>`은 intent와 같게 둔다. 머리말에 `Intent:` 경로를 적고 `Status: draft`로 둔다. "intent의 열린 질문에 대한 답"에는 intent의 열린 질문을 하나도 빠뜨리지 않고 옮겨 답을 적는다.
6. **승인 받기**: 파일 경로와 핵심 내용(선택한 접근법 한 줄, 빌더에게 맡긴 것 개수, 답한 열린 질문 수 / 전체 수)을 보여 주고 승인을 묻는다. 답하지 못한 열린 질문이 있으면 승인을 묻기 전에 그 질문부터 해결한다. 수정 요청이 오면 반영하고 다시 묻는다.
7. **커밋**: 승인되면 spec을 `Status: approved`로 바꾸고 `spec: <이름>` 메시지로 그 파일만 커밋한다. 사용자가 커밋하지 말라고 하면 파일만 남긴다.
8. **다음 단계 안내**: "이 spec으로 Build(plan 작성)를 시작할까요? (`/baton:plan`)" 한 줄로 묻고 멈춘다.
