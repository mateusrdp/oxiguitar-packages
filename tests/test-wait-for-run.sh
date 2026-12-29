#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Tries scripts/release/wait-for-run.sh and preflight.sh, with app-token.sh
# and retry-unstarted.sh, against stand-ins for `gh` and `curl`: a run that passes,
# one that isn't there yet, one GitHub had no machine for that passes at the
# next attempt, a panic, no app key, a dry run, and one that never ends; a
# pre-flight that passes, one that fails, one of a repository without any, and
# one that develop left behind. Run by CI.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail() { echo "FAILED: $*" >&2; exit 1; }

mkdir "$work/bin"
cp "$here/gh-stand-in.sh" "$work/bin/gh"
# curl: the app's installation, and its token once the JWT checks out with
# the app's public key.
cat > "$work/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -euo pipefail
auth=""; url=""
while (( $# )); do
  case "$1" in
    -H) [[ "$2" == Authorization:* ]] && auth="${2#Authorization: Bearer }"; shift 2 ;;
    --data|-X) shift 2 ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
IFS=. read -r h p s <<< "$auth"
unb64() { local x; x="$(tr -- '-_' '+/')"; while (( ${#x} % 4 )); do x+="="; done; printf '%s' "$x" | openssl base64 -d -A; }
printf '%s.%s' "$h" "$p" | openssl dgst -sha256 -verify "$PUBLIC_KEY" -signature <(printf '%s' "$s" | unb64) > /dev/null \
  || { echo "bad JWT" >&2; exit 22; }
printf '%s' "$p" | unb64 | jq -e '.iss == "4242"' > /dev/null || { echo "bad issuer" >&2; exit 22; }
case "$url" in
  */repos/owner/repo/installation) echo '{"id": 5}' ;;
  */app/installations/5/access_tokens) echo '{"token": "app-token"}' ;;
  *) echo "unexpected curl $url" >&2; exit 22 ;;
esac
CURL
chmod +x "$work/bin/curl"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$work/key.pem" 2> /dev/null
export PUBLIC_KEY="$work/public.pem"
openssl pkey -in "$work/key.pem" -pubout -out "$PUBLIC_KEY"

export PATH="$work/bin:$PATH" OWNER=owner REPO=repo GH_TOKEN=read-token WAIT_SECONDS=0
key="$(cat "$work/key.pem")"
export RELEASE_APP_ID=4242 RELEASE_APP_KEY="$key"

run() { echo "{\"id\": 9, \"status\": \"$1\", \"conclusion\": $2, \"run_attempt\": $3}"; }
# case_ NAME: a run whose only failed job says $1; what GitHub answers about
# the run comes on stdin, a line each time it is asked.
case_() {
    export STATE="$work/$1"
    mkdir "$STATE"
    cat > "$STATE/actions-runs-9"
    : > "$STATE/log"
    echo '{"jobs": [{"id": 1, "name": "Test (macOS)", "conclusion": "cancelled"}]}' > "$STATE/actions-runs-9-jobs"
    jq -nc --arg text "$2" '[{message: $text}]' > "$STATE/check-runs-1-annotations"
}
wait_for() { "$here/../scripts/release/wait-for-run.sh" "$@" > "$STATE/out" 2>&1; }
none="not acquired by Runner of type hosted"

case_ passes "" <<< "$(run in_progress null 1; run completed '"success"' 1)"
wait_for 5 9 || fail "passes: $(cat "$STATE/out")"
[[ ! -s "$STATE/log" ]] || fail "passes: ran jobs again"

# By the push that started it, which GitHub lists only after a while.
case_ by-push "" <<< "$(run completed '"success"' 1)"
{ echo '{"workflow_runs": []}'; echo "{\"workflow_runs\": [$(run completed '"success"' 1)]}"; } > "$STATE/actions-workflows-ci.yml-runs"
wait_for 5 ci.yml develop abcdef || fail "by-push: $(cat "$STATE/out")"

# Asked once by the wait and once by the retry, then the next attempt.
case_ no-machine "$none" <<< "$(run completed '"failure"' 1; run completed '"failure"' 1; run queued null 2; run completed '"success"' 2)"
wait_for 5 9 || fail "no-machine: $(cat "$STATE/out")"
[[ "$(cat "$STATE/log")" == "actions/runs/9/rerun-failed-jobs app-token" ]] || fail "no-machine: $(cat "$STATE/log")"

case_ panic "Process completed with exit code 101." <<< "$(run completed '"failure"' 1)"
if wait_for 5 9; then fail "panic passed"; fi
[[ ! -s "$STATE/log" ]] || fail "panic: ran jobs again"
grep -q '::error::https://github.com/owner/repo/actions/runs/9 (attempt 1): failure' "$STATE/out" || fail "panic: $(cat "$STATE/out")"

case_ no-key "$none" <<< "$(run completed '"failure"' 1)"
if RELEASE_APP_KEY="" wait_for 5 9; then fail "no-key passed"; fi
grep -q 'Actions: Read and write' "$STATE/out" || fail "no-key: $(cat "$STATE/out")"

case_ dry-run "$none" <<< "$(run completed '"failure"' 1)"
if wait_for 0 9; then fail "dry-run passed"; fi
[[ ! -s "$STATE/log" ]] || fail "dry-run: ran jobs again"

case_ never-ends "" <<< "$(run in_progress null 1)"
if wait_for 0 9; then fail "never-ends passed"; fi
grep -q 'did not finish in time' "$STATE/out" || fail "never-ends: $(cat "$STATE/out")"

# The pre-flight of a repository whose CI takes systems and whose Release
# workflow takes none. preflight NAME HEAD CONCLUSION: the run it starts.
preflight() {
    local flows="$work/$1-checkout/.github/workflows"
    case_ "$1" "Process completed with exit code 101." <<< ""
    mkdir -p "$flows"
    printf 'on:\n  push:\n  workflow_dispatch:\n    inputs:\n      systems:\n        type: string\n' > "$flows/ci.yml"
    printf 'on:\n  push:\n  workflow_dispatch:\n' > "$flows/release.yml"
    echo "{\"id\": 500, \"head_sha\": \"$2\", \"status\": \"completed\", \"conclusion\": \"$3\", \"run_attempt\": 1}" > "$STATE/actions-runs-500"
    cp "$STATE/actions-runs-9-jobs" "$STATE/actions-runs-500-jobs"
    "$here/../scripts/release/preflight.sh" "$work/$1-checkout" abcdef > "$STATE/out" 2>&1
}
preflight preflight abcdef success || fail "preflight: $(cat "$STATE/out")"
[[ "$(cat "$STATE/log")" == "actions/workflows/ci.yml/dispatches app-token" ]] || fail "preflight: $(cat "$STATE/log")"
grep -q 'release.yml of owner/repo has no pre-flight' "$STATE/out" || fail "preflight: $(cat "$STATE/out")"
if preflight preflight-fails abcdef failure; then fail "preflight-fails passed"; fi
grep -q 'Nothing was changed' "$STATE/out" || fail "preflight-fails: $(cat "$STATE/out")"
if preflight preflight-late 123456789 success; then fail "preflight-late passed"; fi
grep -q 'develop moved on to 1234567' "$STATE/out" || fail "preflight-late: $(cat "$STATE/out")"
cp "$work/preflight-checkout/.github/workflows/release.yml" "$work/preflight-checkout/.github/workflows/ci.yml"
: > "$STATE/log"
"$here/../scripts/release/preflight.sh" "$work/preflight-checkout" abcdef > "$STATE/out" 2>&1 || fail "no preflight: $(cat "$STATE/out")"
[[ ! -s "$STATE/log" ]] || fail "no preflight: started something"

echo "wait-for-run: all cases passed"
