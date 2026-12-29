#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Tests and packages develop on every system before a release changes
# anything. Pull requests and pushes try Linux only (scripts/ci/plan.sh), so
# this is where a fault of Windows, macOS or a package shows, while it can
# still be fixed on develop and no version is spent.
#
# It starts the repository's CI and Release workflows by hand for all three
# systems and waits for both, even when one fails, so that one pre-flight shows
# every fault. A workflow without the `systems` input has no pre-flight.
#
# Usage: preflight.sh CHECKOUT SHA
#   CHECKOUT  the repository at SHA, the commit develop is at
# Environment: OWNER, REPO, GH_TOKEN, RELEASE_APP_ID and RELEASE_APP_KEY, as in
# wait-for-run.sh.

set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
checkout="${1:?usage: preflight.sh CHECKOUT SHA}"
sha="${2:?usage: preflight.sh CHECKOUT SHA}"
: "${OWNER:?}" "${REPO:?}"

# Whether a workflow can be started for the systems named. BaseLoader, as YAML
# 1.1 reads the key "on" as true.
takes_systems() {
    python3 - "$1" <<'PY'
import sys, yaml
on = yaml.load(open(sys.argv[1], encoding="utf-8"), yaml.BaseLoader)["on"]
by_hand = on.get("workflow_dispatch") if isinstance(on, dict) else None
print("systems" in ((by_hand or {}).get("inputs") or {}))
PY
}

runs=()
token=""
for workflow in ci.yml release.yml; do
    file="$checkout/.github/workflows/$workflow"
    [[ -e "$file" ]] || continue
    if [[ "$(takes_systems "$file")" != True ]]; then
        echo "$workflow of $OWNER/$REPO has no pre-flight: it has no \`systems\` input."
        continue
    fi
    [[ -n "$token" ]] || token="$("$here/app-token.sh")"
    run="$(GH_TOKEN="$token" gh api -X POST "repos/$OWNER/$REPO/actions/workflows/$workflow/dispatches" \
        -f ref=develop -f 'inputs[systems]=linux windows macos' -F return_run_details=true --jq .workflow_run_id)"
    echo "Pre-flight, $workflow: https://github.com/$OWNER/$REPO/actions/runs/$run" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
    tried="$(gh api "repos/$OWNER/$REPO/actions/runs/$run" --jq .head_sha)"
    if [[ "$tried" != "$sha" ]]; then
        echo "::error::develop moved on to ${tried:0:7} meanwhile: run Release again"
        exit 1
    fi
    runs+=("$run")
done

code=0
for run in "${runs[@]}"; do
    "$here/wait-for-run.sh" 180 "$run" || code=1
done
(( code == 0 )) || echo "::error::The pre-flight failed. Nothing was changed: fix it on develop, then run Release again."
exit "$code"
