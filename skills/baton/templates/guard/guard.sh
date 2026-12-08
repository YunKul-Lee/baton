#!/usr/bin/env bash
# Baton guard — Claude Code PreToolUse hook (Bash).
# guard-rules.txt의 규칙(판정<TAB>이유<TAB>정규식)에 걸리는 명령을 ask 또는 deny로 판정한다.
# 걸리지 않으면 아무것도 출력하지 않아 평소 권한 흐름을 따른다.
# 실수 방지 장치이며 보안 경계가 아니다.
set -u

rules="${BATON_GUARD_RULES:-$(dirname "$0")/guard-rules.txt}"

# stdin JSON에서 tool_input.command를 꺼낸다. 문자열 안의 줄바꿈은 \n으로 이스케이프되어 있으므로
# 실제 줄바꿈을 지워도 내용은 바뀌지 않는다.
raw="$(tr -d '\r\n' | sed -nE 's/.*"command"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p')"
[ -z "$raw" ] && exit 0

# 이스케이프를 푼다. \\를 먼저 임시 문자로 바꿔 \\n이 줄바꿈으로 풀리지 않게 한다.
# 정규식은 한 줄 문자열에 맞추므로 줄바꿈과 탭은 공백으로 바꾼다.
sep=$'\001'
cmd="$(printf '%s' "$raw" | sed -e "s/\\\\\\\\/$sep/g" -e 's/\\[nrt]/ /g' -e 's/\\"/"/g' -e 's/\\\//\//g' -e "s/$sep/\\\\/g")"

deny=()
ask=()
errors=()

if [ ! -f "$rules" ] || [ ! -r "$rules" ]; then
  errors+=("$rules 없음 또는 읽을 수 없음")
else
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="$(printf '%s' "$line" | sed -E 's/[[:space:]]+$//')"
    case "$line" in '' | '#'*) continue ;; esac
    IFS=$'\t' read -r decision reason re extra <<<"$line"
    if [ -z "${re:-}" ] || [ -n "${extra:-}" ]; then
      errors+=("${n}번째 줄 칸 수"); continue
    fi
    case "$decision" in
      ask | deny) ;;
      *) errors+=("${n}번째 줄 판정 '$decision'"); continue ;;
    esac
    printf '%s' "$cmd" | grep -Eq -- "$re"
    case $? in
      0) if [ "$decision" = deny ]; then deny+=("$reason"); else ask+=("$reason"); fi ;;
      1) ;;
      *) errors+=("${n}번째 줄 정규식") ;;
    esac
  done <"$rules"
fi

join() { local IFS=$'\001'; local s="$*"; printf '%s' "${s//$'\001'/, }"; }

if [ ${#deny[@]} -gt 0 ]; then
  decision=deny; reason="$(join "${deny[@]}")"
elif [ ${#errors[@]} -gt 0 ]; then
  decision=ask; reason="규칙 파일 오류 — $(join "${errors[@]}")"
elif [ ${#ask[@]} -gt 0 ]; then
  decision=ask; reason="$(join "${ask[@]}")"
else
  exit 0
fi

reason="$(printf '%s' "Baton guard: $reason" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"%s","permissionDecisionReason":"%s"}}\n' "$decision" "$reason"
