#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Waits for a workflow run of OWNER/REPO, and fails unless it passes. Used by
# the Release workflow, for CI on develop and on the release commit, for the
# tests on macOS, and for the packages of the tag.
#
# A run that failed only because GitHub had no machine for a job is run again
# (scripts/ci/retry-unstarted.sh) and waited for. Any other failure ends the
# wait at once: it needs fixing, not another try (Mateus, 29 Dec 2026).
#
# Usage: wait-for-run.sh MINUTES RUN-ID
#        wait-for-run.sh MINUTES WORKFLOW-FILE BRANCH-OR-TAG SHA
#   The second form takes the newest run that a push of SHA started, once there
#   is one. MINUTES 0 looks once (a dry run) and runs nothing again.
# Environment: OWNER, REPO, GH_TOKEN (the workflow's own token reads a public
# repository); RELEASE_APP_ID and RELEASE_APP_KEY to run jobs again: an app
# token lasts an hour and a wait can be longer, so one is made for each retry.
# WAIT_SECONDS (default 60) is for the tests.

set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
usage="usage: wait-for-run.sh MINUTES RUN-ID | MINUTES WORKFLOW-FILE BRANCH-OR-TAG SHA"
(( $# == 2 || $# == 4 )) || { echo "$usage" >&2; exit 2; }
: "${OWNER:?}" "${REPO:?}"
minutes="$1"
shift
pause="${WAIT_SECONDS:-60}"

# Prints "ID STATUS CONCLUSION ATTEMPT" of the run, or nothing while there is none.
look() {
    local shape='"\(.id) \(.status) \(.conclusion) \(.run_attempt)"'
    if (( $# == 1 )); then
        gh api "repos/$OWNER/$REPO/actions/runs/$1" --jq "$shape"
    else
        gh api "repos/$OWNER/$REPO/actions/workflows/$1/runs?event=push&branch=$2&head_sha=$3&per_page=1" \
            --jq ".workflow_runs[] | $shape"
    fi
}

retry() {
    local token
    token="$("$here/app-token.sh")" || {
        echo "::error::no token to run the jobs again: give the GitHub App \"Actions: Read and write\" (RELEASING.md)"
        return 1
    }
    GH_TOKEN="$token" "$here/../ci/retry-unstarted.sh" "$OWNER/$REPO" "$1"
}

deadline=$((SECONDS + minutes * 60))
while :; do
    # GitHub not answering, or a retry it refused, is looked at again next time.
    read -r id status conclusion attempt < <(look "$@") || id=""
    if [[ -n "$id" && "$status" == completed ]]; then
        url="https://github.com/$OWNER/$REPO/actions/runs/$id"
        if [[ "$conclusion" == success ]]; then
            echo "$url passed"
            exit 0
        fi
        code=1
        if (( minutes > 0 )); then
            code=0
            retry "$id" || code=$?
        fi
        if (( code == 1 )); then
            echo "::error::$url (attempt $attempt): $conclusion"
            exit 1
        fi
    fi
    (( SECONDS < deadline )) || { echo "::error::${url:-The run for $*} did not finish in time"; exit 1; }
    sleep "$pause"
done
