#!/usr/bin/env bash
# Classify a change into a CI lane from the changed paths. Template for every repo (F:\hestia\docs\ci_platform_plan.md, section 4a).
#
#   classify_change.sh <base-sha> [head-sha]
#
# Prints "lane=<docs|workflow|full>" and "reason=<text>" (also appended to $GITHUB_OUTPUT and $GITHUB_STEP_SUMMARY when set).
#
# The one rule: no check that could fail because of this change may be skipped. Any doubt means full.
#   docs      only documents nothing reads (patterns under `docs` in the conf file)
#   workflow  only workflow edits whose changed lines are all runner, concurrency, retention or comment lines (NOT timeout-minutes: a lower timeout can fail the shards the smoke run skips)
#   full      everything else, and every case of doubt: no base, unreachable base, empty diff, failed diff, unknown path
#
# The conf file (default .github/ci_lanes.conf) has one pattern per line, shell glob syntax, two kinds:
#   docs <glob>   a path that is a plain document (Markdown outside code folders, docs/, templates, LICENSE)
#   run  <glob>   a path that always forces full even if a docs pattern also matches (for example CREDITS.md that a test reads)
# `run` is checked first. Lines starting with # and blank lines are ignored.
set -u

BASE="${1:-}"
HEAD="${2:-HEAD}"
CONF="${CI_LANES_CONF:-.github/ci_lanes.conf}"

emit() {
  lane="$1"; reason="$2"
  echo "lane=$lane"
  echo "reason=$reason"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then { echo "lane=$lane"; echo "reason=$reason"; } >> "$GITHUB_OUTPUT"; fi
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "CI lane: **$lane** ($reason)" >> "$GITHUB_STEP_SUMMARY"; fi
  exit 0
}

[ -n "$BASE" ] && [ "$BASE" != "0000000000000000000000000000000000000000" ] || emit full "no base to compare against"
git cat-file -e "$BASE^{commit}" 2>/dev/null || git fetch --no-tags --depth=1 origin "$BASE" 2>/dev/null || emit full "base $BASE cannot be fetched"
files=$(git diff --name-only --no-renames "$BASE" "$HEAD" 2>/dev/null) || emit full "git diff failed"
[ -n "$files" ] || emit full "empty diff"
[ -f "$CONF" ] || emit full "no lane config at $CONF"

matches() { # matches <kind> <path>
  local kind="$1" path="$2" k pat
  while read -r k pat; do
    # A conf checked out with CRLF line endings (Windows autocrlf) leaves a carriage return on every pattern: strip it.
    k="${k%$'\r'}"; pat="${pat%$'\r'}"
    case "$k" in ''|'#'*) continue ;; esac
    [ "$k" = "$kind" ] || continue
    # shellcheck disable=SC2254
    case "$path" in $pat) return 0 ;; esac
  done < "$CONF"
  return 1
}

SAFE_LINE='^[+-][[:space:]]*(#.*|runs-on:.*|concurrency:.*|group:.*|cancel-in-progress:.*|retention-days:.*)?$'

lane=docs
reason="every changed path is a document"
while IFS= read -r f; do
  if matches run "$f"; then emit full "$f is read by the build or a test"; fi
  case "$f" in
    .github/workflows/*.yml|.github/workflows/*.yaml)
      changed=$(git diff -U0 --no-color "$BASE" "$HEAD" -- "$f" | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)') || emit full "diff of $f failed"
      if [ -z "$changed" ]; then emit full "no readable changed lines in $f"; fi
      if printf '%s\n' "$changed" | grep -vqE "$SAFE_LINE"; then emit full "$f changes job logic"; fi
      lane=workflow; reason="workflow edit limited to runner, concurrency, retention or comment lines"
      ;;
    *)
      if matches docs "$f"; then :; else emit full "$f can affect the build or a test"; fi
      ;;
  esac
done <<< "$files"

emit "$lane" "$reason"
