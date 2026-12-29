#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Tries scripts/ci/retry-unstarted.sh: only a run in which every failed job
# never got a machine is run again, and not for ever. Run by CI.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cp "$here/gh-stand-in.sh" "$work/bin/gh"
export PATH="$work/bin:$PATH" GH_TOKEN=token

note='The job was not acquired by Runner of type hosted even after multiple attempts'
# case_ NAME EXIT-CODE ATTEMPT JOB...: JOB is NAME:CONCLUSION:ITS NOTE.
case_() {
    local name="$1" want="$2" attempt="$3" id=0 job code=0 title conclusion text
    shift 3
    export STATE="$work/$name"
    [[ -d "$STATE" ]] || mkdir "$STATE"
    echo "{\"status\": \"${STATUS:-completed}\", \"run_attempt\": $attempt}" > "$STATE/actions-runs-9"
    : > "$STATE/log"
    for job in "$@"; do
        id=$((id + 1))
        IFS=: read -r title conclusion text <<< "$job"
        jq -nc --arg text "$text" '[{message: "Something else"}, {message: $text}]' > "$STATE/check-runs-$id-annotations"
        jq -nc --argjson id "$id" --arg name "$title" --arg conclusion "$conclusion" '{id: $id, name: $name, conclusion: $conclusion}'
    done | jq -sc '{jobs: .}' > "$STATE/actions-runs-9-jobs"
    "$here/../scripts/ci/retry-unstarted.sh" owner/repo 9 > "$STATE/out" 2>&1 || code=$?
    [[ "$code" == "$want" ]] || { cat "$STATE/out"; echo "FAILED: $name: exit $code, not $want"; exit 1; }
    want=$(( want == 0 && ${POSTS:-1} ))
    [[ "$(wc -l < "$STATE/log")" == "$want" || -e "$STATE/refuse" ]] || { cat "$STATE/log"; echo "FAILED: $name: requests"; exit 1; }
}

case_ no-machine 0 1 "Test (macOS):cancelled:$note" "Test (Linux):success:" "Package:skipped:" "ci-success:failure:exit code 1"
case_ two-without 0 9 "Test (macOS):cancelled:$note" "Template (macOS):cancelled:$note"
case_ a-panic 1 1 "Test (macOS):failure:Process completed with exit code 101." "ci-success:failure:exit code 1"
case_ a-panic-elsewhere 1 1 "Test (macOS):cancelled:$note" "Test (Linux):failure:Process completed with exit code 101."
case_ cancelled-by-hand 1 1 "Test (macOS):cancelled:The run was canceled by @mateusrdp."
case_ out-of-time 1 1 "Test (Linux):timed_out:The job has exceeded the maximum execution time"
case_ tenth-attempt 1 10 "Test (macOS):cancelled:$note"
case_ only-the-sum 1 1 "ci-success:failure:exit code 1"
POSTS=0 STATUS=in_progress case_ running-already 0 2 "Test (macOS):cancelled:$note"
mkdir "$work/refused"; touch "$work/refused/refuse"
case_ refused 2 1 "Test (macOS):cancelled:$note"

echo "retry-unstarted: all cases passed"
