# Lessons

일하면서 배운 것을 적는다. 항목마다 무슨 일이 있었는지, 왜 그랬는지, 재발을 막는 장치가 무엇인지 남긴다.

## 2026-12-08 — 내장 `Edit` 규칙은 Bash로 하는 파일 수정을 막지 못한다

- **무슨 일**: approval-guard 예시 저장소에서 `.env`를 `Edit(/.env*)` ask 규칙으로 보호했다. auto mode 세션에서 Claude에게 `.env` 수정과 `.env.local` 생성을 시키자, Claude는 Edit·Write 도구 대신 Bash의 `sed -i`, `touch`를 썼고, 확인 없이 실행됐다.
- **왜**: 권한 규칙 `Edit(...)`는 파일 편집 도구에만 적용되고 Bash 명령에는 적용되지 않는다. 테스트(`guard.sh` 판정 테스트)는 규칙이 맞게 판정하는지만 보므로 이 구멍을 잡을 수 없었다. 실제 세션에서 시켜 보고 나서야 드러났다.
- **장치**:
  - 템플릿 `guard-rules.txt`에 Bash 명령의 `.env` 접근을 ask로 잡는 hook 규칙을 공통 기본으로 넣었다.
  - `/baton:guard`는 `Edit(...)` 파일 보호 규칙을 만들 때마다 같은 경로를 Bash에서 잡는 hook 규칙을 짝으로 만든다.
  - 테스트 사례에 `sed -i … .env`, `>> .env`, `touch .env.local`, `. ./.env`를 넣었다.
- **일반화**: 권한 규칙이나 hook을 만들면 단위 테스트로 끝내지 말고, 실제 세션에서 Claude에게 그 작업을 시켜 본다. Claude는 막힌 도구 대신 다른 도구로 같은 일을 하려 한다.
- 관련: `intent/2026-12-08-approval-guard.md`, `docs/specs/2026-12-08-approval-guard-design.md` (변경 이력)
