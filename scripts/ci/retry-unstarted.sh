#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Runs the failed jobs of a finished workflow run again when all that went
# wrong is that GitHub had no machine for them. Used by retry.yml and by the
# Release workflow (wait-for-run.sh).
#
# GitHub cancels a job that got no machine in 15 minutes, and says so in a
# note on it. No setting makes it wait longer (timeout-minutes counts from the
# job's start), so asking again is the only way to wait. That note is the one
# thing looked for: a job that failed, or that somebody cancelled, never has it
# (checked on 1,456 of our jobs, 29 Dec 2026), and one such job is enough to
# leave the whole run red.
#
# Usage: retry-unstarted.sh OWNER/REPO RUN-ID
# Exits with 0 when the jobs run again, 1 when they must not (the reason is
# printed), 2 when GitHub refused or didn't answer.
# Environment: GH_TOKEN, with Actions: write on the repository; MAX_ATTEMPTS
# (default 10; two tries in three get a Mac, so ten all but always do).

set -euo pipefail

repo="${1:?usage: retry-unstarted.sh OWNER/REPO RUN-ID}"
run="${2:?usage: retry-unstarted.sh OWNER/REPO RUN-ID}"
max="${MAX_ATTEMPTS:-10}"
url="https://github.com/$repo/actions/runs/$run"

read -r status attempt < <(gh api "repos/$repo/actions/runs/$run" --jq '"\(.status) \(.run_attempt)"') || exit 2
if [[ "$status" != completed ]]; then
    echo "$url is running again already"
    exit 0
fi

# ci-success only sums up the others.
jobs="$(gh api --paginate "repos/$repo/actions/runs/$run/jobs?per_page=100" --jq '.jobs[]
    | select(.name != "ci-success" and (.conclusion | IN("success", "skipped", "neutral") | not))
    | "\(.id) \(.name)"')" || exit 2
if [[ -z "$jobs" ]]; then
    echo "No failed job in $url"
    exit 1
fi
while read -r id name; do
    notes="$(gh api "repos/$repo/check-runs/$id/annotations" --jq '.[].message')" || exit 2
    if ! grep -qF 'not acquired by Runner' <<< "$notes"; then
        echo "Not run again: \"$name\" got a machine and failed, or was cancelled ($url)"
        exit 1
    fi
done <<< "$jobs"

if (( attempt >= max )); then
    echo "GitHub had no machine in $attempt attempts: giving up on $url"
    exit 1
fi
gh api -X POST "repos/$repo/actions/runs/$run/rerun-failed-jobs" > /dev/null || exit 2
echo "::notice::GitHub had no machine for: $(cut -d ' ' -f 2- <<< "$jobs" | paste -sd ',' | sed 's/,/, /g'). Attempt $((attempt + 1)) of $max: $url"
