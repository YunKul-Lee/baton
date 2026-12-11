#!/usr/bin/env bash
# guard.sh 판정 테스트. 실행: bash tests/guard_test.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GUARD="$ROOT/skills/baton/templates/guard/guard.sh"
RULES="$ROOT/tests/fixtures/guard-rules.txt"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fails=0
total=0

# $1: rules path, $2: raw JSON input → stdout: guard output
run_guard() { printf '%s' "$2" | BATON_GUARD_RULES="$1" bash "$GUARD" 2>/dev/null; }

decision_of() {
  local d
  d="$(printf '%s' "$1" | grep -oE '"permissionDecision":"(ask|deny)"' | head -1 | sed -E 's/.*:"(.*)"/\1/')"
  printf '%s' "${d:-pass}"
}

bash_input() { printf '{"tool_name":"Bash","tool_input":{"command":"%s","description":"%s"}}' "$1" "${2:-}"; }

check() { # name expected actual
  total=$((total + 1))
  if [ "$2" != "$3" ]; then
    fails=$((fails + 1))
    printf 'FAIL %s: expected %s, got %s\n' "$1" "$2" "$3"
  fi
}

# 사례 파일
while IFS=$'\t' read -r expected command description; do
  case "$expected" in ''|'#'*) continue ;; esac
  out="$(run_guard "$RULES" "$(bash_input "$command" "${description:-}")")"
  check "case [$command]" "$expected" "$(decision_of "$out")"
done < "$ROOT/tests/guard_cases.txt"

test_missing_rules() {
  local out; out="$(run_guard "$TMP/none.txt" "$(bash_input 'ls')")"
  check missing_rules ask "$(decision_of "$out")"
  case "$out" in *'규칙 파일 오류'*) ;; *) check missing_rules_reason '규칙 파일 오류' "$out" ;; esac
}

test_bad_line() {
  printf 'warn\t이유\tls\n' > "$TMP/bad1.txt"
  printf 'ask\tls\n' > "$TMP/bad2.txt"
  check bad_decision ask "$(decision_of "$(run_guard "$TMP/bad1.txt" "$(bash_input 'echo hi')")")"
  check bad_columns ask "$(decision_of "$(run_guard "$TMP/bad2.txt" "$(bash_input 'echo hi')")")"
}

test_bad_regex() {
  printf 'ask\t이유\t(psql\n' > "$TMP/bad3.txt"
  check bad_regex ask "$(decision_of "$(run_guard "$TMP/bad3.txt" "$(bash_input 'echo hi')")")"
}

test_comments_only() {
  printf '# 주석\n\n   \n' > "$TMP/empty.txt"
  local out; out="$(run_guard "$TMP/empty.txt" "$(bash_input 'git push --force origin main')")"
  check comments_only '' "$out"
}

test_crlf_rules() {
  sed 's/$/\r/' "$RULES" > "$TMP/crlf.txt"
  sed 's/$/  /' "$RULES" > "$TMP/trailing.txt"
  check crlf_rules deny "$(decision_of "$(run_guard "$TMP/crlf.txt" "$(bash_input 'git push --force origin main')")")"
  check trailing_space_rules deny "$(decision_of "$(run_guard "$TMP/trailing.txt" "$(bash_input 'git push --force origin main')")")"
}

test_reason_json() {
  printf 'ask\t운영 "DB" \\ 접속\tpsql\n' > "$TMP/reason.txt"
  local out reason
  out="$(run_guard "$TMP/reason.txt" "$(bash_input 'psql x')")"
  reason="$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin)["hookSpecificOutput"]["permissionDecisionReason"])' 2>&1)"
  check reason_json 'Baton guard: 운영 "DB" \ 접속' "$reason"
}

test_multi_reason() {
  local out reason
  out="$(run_guard "$RULES" "$(bash_input 'psql $PROD_URL; flyway migrate')")"
  reason="$(printf '%s' "$out" | sed -nE 's/.*"permissionDecisionReason":"([^"]*)".*/\1/p')"
  check multi_reason 'Baton guard: 운영 DB 접속, DB 마이그레이션' "$reason"
}

test_no_command() {
  local out; out="$(run_guard "$RULES" '{"tool_name":"Read","tool_input":{"file_path":"/x"}}')"
  check no_command '' "$out"
}

test_template_rules() {
  local t="$ROOT/skills/baton/templates/guard/guard-rules.txt"
  check template_force_push deny "$(decision_of "$(run_guard "$t" "$(bash_input 'git push --force origin main')")")"
  check template_push pass "$(decision_of "$(run_guard "$t" "$(bash_input 'git push origin main')")")"
  check template_ls pass "$(decision_of "$(run_guard "$t" "$(bash_input 'ls')")")"
  local c
  for c in 'git push origin main --force' 'git push origin main -f' 'git push -uf origin main' \
           'git push origin +main' 'git push origin +HEAD:main' 'git push --force-with-lease origin master' \
           'git push -f origin main'; do
    check "template_deny [$c]" deny "$(decision_of "$(run_guard "$t" "$(bash_input "$c")")")"
  done
  for c in 'git push --follow-tags origin main' 'git push origin hotfix-for-main' 'git push -u origin main' \
           'git push --force origin feature' 'git push origin main:feature'; do
    check "template_pass [$c]" pass "$(decision_of "$(run_guard "$t" "$(bash_input "$c")")")"
  done
}

test_template_env() {
  local t="$ROOT/skills/baton/templates/guard/guard-rules.txt" c
  for c in "sed -i '' 's/x/y/' .env" 'echo A=1 >> .env' 'touch .env.local' 'set -a && . ./.env && set +a'; do
    check "template_env_ask [$c]" ask "$(decision_of "$(run_guard "$t" "$(bash_input "$c")")")"
  done
  for c in 'node -e \"console.log(process.env.X)\"' 'ls src/environment.ts' 'git status'; do
    check "template_env_pass [$c]" pass "$(decision_of "$(run_guard "$t" "$(bash_input "$c")")")"
  done
}

test_unreadable_rules() {
  [ "$(id -u)" -eq 0 ] && return 0
  cp "$RULES" "$TMP/noread.txt"; chmod 000 "$TMP/noread.txt"
  check unreadable_rules ask "$(decision_of "$(run_guard "$TMP/noread.txt" "$(bash_input 'ls')")")"
  chmod 600 "$TMP/noread.txt"
}

# 템플릿 settings.json에 등록된 hook 명령을 Claude Code처럼 sh -c로 실행한다.
# 경로에 공백이 있고 guard.sh에 실행 권한이 없어도 동작해야 한다.
test_template_hook_command() {
  local proj="$TMP/my proj" cmd out
  mkdir -p "$proj/.claude/hooks"
  cp "$GUARD" "$proj/.claude/hooks/guard.sh"; chmod 644 "$proj/.claude/hooks/guard.sh"
  cp "$RULES" "$proj/.claude/hooks/guard-rules.txt"
  cmd="$(sed -nE 's/.*"command": "(.*)"$/\1/p' "$ROOT/skills/baton/templates/guard/settings.json" | sed 's/\\"/"/g')"
  out="$(bash_input 'git push --force origin main' | CLAUDE_PROJECT_DIR="$proj" sh -c "$cmd" 2>/dev/null)"
  check template_hook_command deny "$(decision_of "$out")"
}

test_missing_rules
test_bad_line
test_bad_regex
test_comments_only
test_crlf_rules
test_reason_json
test_multi_reason
test_no_command
test_template_rules
test_template_env
test_unreadable_rules
test_template_hook_command

printf '%d/%d passed\n' "$((total - fails))" "$total"
[ "$fails" -eq 0 ]
