#!/usr/bin/env bash
# Tests for classify_change.sh. Builds a throwaway git repo and checks the lane for each kind of change.
#   bash test_classify_change.sh [path-to-classify_change.sh]
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLASSIFY="${1:-$HERE/classify_change.sh}"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cd "$TMP" || exit 1
git init -q -b main . && git config user.email t@t && git config user.name t && git config core.autocrlf true
mkdir -p .github/workflows docs src
cat > .github/ci_lanes.conf <<'EOF'
# docs patterns
run  CREDITS.md
run  docs/art_sourcing.md
docs docs/*
docs *.md
docs LICENSE
EOF
printf 'name: c\non: {pull_request: {}}\njobs:\n  t:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo hi\n' > .github/workflows/check.yml
echo a > README.md; echo a > docs/a.md; echo a > CREDITS.md; echo a > docs/art_sourcing.md; echo a > src/code.gd
git add -A && git commit -q -m base && BASE=$(git rev-parse HEAD)

fail=0
expect() { # expect <name> <lane>
  got=$(CI_LANES_CONF=.github/ci_lanes.conf bash "$CLASSIFY" "$BASE" HEAD | sed -n 's/^lane=//p')
  if [ "$got" = "$2" ]; then echo "ok    $1 -> $got"; else echo "FAIL  $1: wanted $2, got $got"; fail=1; fi
  git reset -q --hard "$BASE"
}
change() { git add -A && git commit -q -m c; }

echo b >> README.md; echo b >> docs/a.md; change; expect "docs only" docs
echo b >> CREDITS.md; change; expect "CREDITS.md is read by a test" full
echo b >> docs/art_sourcing.md; change; expect "run pattern beats docs/*" full
echo b >> src/code.gd; change; expect "code" full
echo b >> README.md; echo b >> src/code.gd; change; expect "docs plus code" full
sed -i "s/runs-on: ubuntu-latest/runs-on: \${{ vars.CI_RUNNER == 'aws' \&\& 'x' || 'ubuntu-latest' }}/" .github/workflows/check.yml; change; expect "runner label only" workflow
sed -i 's/jobs:/# a comment\njobs:/' .github/workflows/check.yml; change; expect "comment only" workflow
sed -i 's/    steps:/    timeout-minutes: 1\n    steps:/' .github/workflows/check.yml; git diff --quiet && { echo 'FAIL  timeout edit produced no diff (test bug)'; fail=1; }; change; expect "timeout change can fail skipped shards" full
sed -i 's/run: echo hi/run: echo changed/' .github/workflows/check.yml; change; expect "step logic" full
echo "      - run: echo extra" >> .github/workflows/check.yml; change; expect "added step" full
sed -i "s/runs-on: ubuntu-latest/runs-on: ubuntu-24.04/" .github/workflows/check.yml; echo b >> README.md; change; expect "runner plus docs" workflow
sed -i "s/runs-on: ubuntu-latest/runs-on: ubuntu-24.04/" .github/workflows/check.yml; echo b >> src/code.gd; change; expect "runner plus code" full
echo b >> unknown.xyz; change; expect "unknown path" full
git commit -q --allow-empty -m empty; expect "empty diff" full
got=$(bash "$CLASSIFY" "" HEAD | sed -n 's/^lane=//p'); [ "$got" = full ] && echo "ok    no base -> full" || { echo "FAIL  no base: got $got"; fail=1; }
got=$(bash "$CLASSIFY" "0000000000000000000000000000000000000000" HEAD | sed -n 's/^lane=//p'); [ "$got" = full ] && echo "ok    zero base -> full" || { echo "FAIL  zero base: got $got"; fail=1; }
got=$(bash "$CLASSIFY" "deadbeefdeadbeefdeadbeefdeadbeefdeadbeef" HEAD | sed -n 's/^lane=//p'); [ "$got" = full ] && echo "ok    unreachable base -> full" || { echo "FAIL  unreachable base: got $got"; fail=1; }
# A conf with CRLF line endings (Windows autocrlf) must classify the same as one with LF
git reset -q --hard "$BASE"; awk '{printf "%s\r\n",$0}' .github/ci_lanes.conf > .github/ci_lanes.tmp && mv .github/ci_lanes.tmp .github/ci_lanes.conf; od -c .github/ci_lanes.conf | grep -q '\\r' || { echo 'FAIL  CRLF setup produced no CR (test bug)'; fail=1; }; echo b >> docs/a.md; git add -A; git commit -q -m c
got=$(bash "$CLASSIFY" "$BASE" HEAD | sed -n 's/^lane=//p'); [ "$got" = docs ] && echo "ok    CRLF conf -> docs" || { echo "FAIL  CRLF conf: got $got"; fail=1; }
git reset -q --hard "$BASE"
mv .github/ci_lanes.conf .github/ci_lanes.conf.off; echo b >> docs/a.md; git add -A; git commit -q -m c
got=$(bash "$CLASSIFY" "$BASE" HEAD | sed -n 's/^lane=//p'); [ "$got" = full ] && echo "ok    missing conf -> full" || { echo "FAIL  missing conf: got $got"; fail=1; }

[ "$fail" = 0 ] && echo "ALL OK" || { echo "FAILURES"; exit 1; }
