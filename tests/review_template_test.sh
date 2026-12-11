#!/usr/bin/env bash
# REVIEW.md·PR 템플릿과 /baton:review 명령 구조 테스트. 실행: bash tests/review_template_test.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TPL="$ROOT/skills/baton/templates/review"
REVIEW="$TPL/REVIEW.md"
PRT="$TPL/pull_request_template.md"
CMD="$ROOT/commands/review.md"
fails=0
total=0

check() { # name expected actual
  total=$((total + 1))
  if [ "$2" != "$3" ]; then
    fails=$((fails + 1))
    printf 'FAIL %s: expected %s, got %s\n' "$1" "$2" "$3"
  fi
}

# 파일에 고정 문자열이 있으면 yes
has() { if [ -f "$1" ] && grep -qF -- "$2" "$1"; then echo yes; else echo no; fi; }
# 고정 문자열이 처음 나오는 줄 번호 (없으면 0)
line_of() { local n; n="$( [ -f "$1" ] && grep -nF -- "$2" "$1" | head -1 | cut -d: -f1)"; echo "${n:-0}"; }
count_of() { if [ -f "$1" ]; then grep -cF -- "$2" "$1"; else echo 0; fi; }

# 고정 문자열들이 주어진 순서로 처음 나타나면 yes
in_order() {
  local file="$1"; shift
  local prev=0 n
  for s in "$@"; do
    n="$(line_of "$file" "$s")"
    if [ "$n" -eq 0 ] || [ "$n" -lt "$prev" ]; then echo no; return; fi
    prev="$n"
  done
  echo yes
}

# --- REVIEW.md ---
check review_exists yes "$( [ -f "$REVIEW" ] && echo yes || echo no)"
check review_sections_order yes "$(in_order "$REVIEW" \
  '## 패스와 지적 형식' '## 이 저장소에서 Important란' '## 항상 확인할 것' '## 보고하지 않을 것' '## intent·spec 준수 패스')"
for item in important always-check skip; do
  check "fill_$item" 1 "$(count_of "$REVIEW" "<!-- baton:fill $item -->")"
done
for s in '[버그]' '[보안]' '[준수]' 'Important' 'Nit' '5개'; do
  check "review_has [$s]" yes "$(has "$REVIEW" "$s")"
done
# 찾기 순서: 준수 패스의 '문서 찾기' 안에서 본문 줄 → 바꾼 파일 → 브랜치 이름
pass_start="$(line_of "$REVIEW" '문서 찾기')"
lookup_order() {
  [ "$pass_start" -gt 0 ] || { echo no; return; }
  local tmp; tmp="$(mktemp)"
  tail -n +"$pass_start" "$REVIEW" > "$tmp"
  in_order "$tmp" 'Intent:' 'intent/' 'docs/specs/' 'docs/plans/' '브랜치 이름'
  rm -f "$tmp"
}
check review_lookup_order yes "$(lookup_order)"
# 'Intent: 없음' 옵트아웃은 1단계에서 먼저 본다 (브랜치 이름 대체보다 앞)
optout_first() {
  [ "$pass_start" -gt 0 ] || { echo no; return; }
  local tmp; tmp="$(mktemp)"
  tail -n +"$pass_start" "$REVIEW" > "$tmp"
  in_order "$tmp" 'Intent: 없음' '브랜치 이름'
  rm -f "$tmp"
}
check review_optout_in_step1 yes "$(optout_first)"
# 채우지 않은 자리표시자 경로는 없는 것으로 보고 다음 단계로
check review_placeholder_path yes "$(has "$REVIEW" '자리표시자')"
for s in '연결된 intent 없음 — 준수 패스 생략' '코드를 문서에 맞춘다' '문서를 고친다 (spec 변경 이력에 남기고 다시 승인)' 'Status' '빌더에게 맡긴 것'; do
  check "review_has [$s]" yes "$(has "$REVIEW" "$s")"
done
check review_no_at_include 0 "$( [ -f "$REVIEW" ] && { grep -c '^@' "$REVIEW" || true; } || echo 0)"
size="$( [ -f "$REVIEW" ] && wc -c < "$REVIEW" | tr -d ' ' || echo 999999)"
check review_size_ok yes "$( [ "$size" -le 150000 ] && echo yes || echo no)"

# --- PR 템플릿 ---
check pr_exists yes "$( [ -f "$PRT" ] && echo yes || echo no)"
for s in '## Baton' 'Intent: 없음 (작은 변경)' '## 검증'; do
  check "pr_has [$s]" yes "$(has "$PRT" "$s")"
done
for re in '^Intent: intent/' '^Spec: docs/specs/' '^Plan: docs/plans/'; do
  check "pr_line [$re]" yes "$( [ -f "$PRT" ] && grep -qE "$re" "$PRT" && echo yes || echo no)"
done

# --- /baton:review 명령 ---
check cmd_exists yes "$( [ -f "$CMD" ] && echo yes || echo no)"
check cmd_has_description yes "$(has "$CMD" 'description:')"
check cmd_has_argument_hint yes "$(has "$CMD" 'argument-hint:')"
# 명령이 가리키는 templates/review/ 경로가 모두 실제로 있는가
refs="$( [ -f "$CMD" ] && grep -oE 'templates/review/[A-Za-z_.-]+' "$CMD" | sort -u)"
check cmd_refs_templates yes "$( [ -n "$refs" ] && echo yes || echo no)"
for r in $refs; do
  check "cmd_ref [$r]" yes "$( [ -f "$ROOT/skills/baton/$r" ] && echo yes || echo no)"
done
# 명령이 템플릿의 연결 지점을 쓰는가
for s in 'baton:fill' '## intent·spec 준수 패스' '## Baton' 'chore: review 설치' '2.1.333'; do
  check "cmd_has [$s]" yes "$(has "$CMD" "$s")"
done

# 근거가 없는 fill 항목의 처리 안내
check cmd_has_empty_fill yes "$(has "$CMD" '해당 없음')"

# README 릴리스 절차가 이 테스트를 돌린다
check readme_release_runs_review_test yes "$(grep -E '^3\. ' "$ROOT/README.md" | grep -qF 'tests/review_template_test.sh' && echo yes || echo no)"

# 테스트 스크립트는 실행 권한이 있다
for t in guard_test.sh review_template_test.sh; do
  check "executable [$t]" yes "$( [ -x "$ROOT/tests/$t" ] && echo yes || echo no)"
done

if [ "$fails" -gt 0 ]; then
  printf '%d/%d failed\n' "$fails" "$total"
  exit 1
fi
printf 'ok %d checks\n' "$total"
