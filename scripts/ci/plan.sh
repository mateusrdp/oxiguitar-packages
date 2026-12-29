#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Decides what a workflow run has to test, and writes it to $GITHUB_OUTPUT.
# Used by plan.yml, which the workflows of every repository call first.
#
#   lint     true or false: the lints, which also compile the code
#   tests    true or false: the tests and builds on Linux and Windows
#   macos    true or false: the jobs that need a Mac
#   systems  $SYSTEMS (matrices by name, each a list of objects with an
#            `os`) without the entries that are not wanted
#
# The rules (Mateus, 29 Dec 2026):
#   - A Mac only for a v* tag, or when asked: started by hand with "macos"
#     ticked, which runs nothing else, or a pull request labelled test-macos.
#     GitHub is short of Macs, and cancels a job that gets none in 15 minutes.
#   - Nothing for a change to documents only.
#   - Nothing for a push whose files passed this same workflow already: a
#     squash merge, or main and develop after a release, is the very tree that
#     was tested before it.
#   - Lints only for a pull request labelled skip-tests. A release tests its
#     own commit in full whatever the label said, as no label reaches a push.
# Anything that can't be found out counts as a reason to test.
#
# Labels are read from GitHub and not from the event, which stays as it was
# when a run is started again: add a label, then "Re-run all jobs".
#
# Environment: GH_TOKEN, REPO (owner/name), EVENT, REF, WORKFLOW (the calling
# workflow's file name); PR (number), BEFORE and AFTER (a push's commits), TREE
# (a push's tree), ASKED (the macos input), SYSTEMS (JSON), as far as the event
# has them.

set -euo pipefail
: "${REPO:?}" "${EVENT:?}" "${REF:?}" "${WORKFLOW:?}" "${GITHUB_OUTPUT:?}"

# Documents no build or test reads. The plugin guide's template is code, the
# Features page is checked against the tests it names, and a document anywhere
# else (fixtures/reference/README.md) may be a test's own.
readonly DOCUMENT='^(docs/|[^/]+\.md$|LICENSE$|\.ua/|\.claude/|\.github/(ISSUE_TEMPLATE/|dependabot\.yml$|pull_request_template\.md$))'
readonly NOT_DOCUMENT='^docs/(plugins/template/|manual/src/features\.md$)'

# The files a change touches, one a line; a moved file under both its names.
readonly NAMES='.filename, (.previous_filename // empty)'
changed() {
    if [[ "$EVENT" == pull_request ]]; then
        gh api --paginate "repos/$REPO/pulls/$PR/files?per_page=100" --jq ".[] | $NAMES"
    else
        # GitHub compares up to 300 files, and doesn't say when it left some out.
        gh api "repos/$REPO/compare/$BEFORE...$AFTER" \
            --jq "if (.files | length) < 300 then .files[] | $NAMES else error(\"too many files\") end"
    fi
}

documents_only() {
    local files
    files="$(changed)" && [[ -n "$files" ]] || return 1
    ! grep -qvE "$DOCUMENT" <<< "$files" && ! grep -qE "$NOT_DOCUMENT" <<< "$files"
}

# Whether this workflow passed on the same tree, for a branch of this
# repository. A run started by hand doesn't count: it may have tested a Mac only.
passed_already() {
    local passed
    [[ -n "${TREE:-}" ]] || return 1
    passed="$(gh api "repos/$REPO/actions/workflows/$WORKFLOW/runs?status=success&per_page=100" \
        | jq --arg tree "$TREE" --arg repo "$REPO" 'any(.workflow_runs[];
            .head_commit.tree_id == $tree and .head_repository.full_name == $repo
            and (.event == "push" or .event == "pull_request"))')" || return 1
    [[ "$passed" == true ]]
}

lint=true tests=true macos=false why="Everything but macOS."
case "$EVENT" in
    workflow_dispatch)
        if [[ "${ASKED:-}" == true ]]; then
            lint=false tests=false macos=true why="macOS alone, as asked."
        fi ;;
    pull_request)
        labels="$(gh api "repos/$REPO/issues/$PR/labels" --jq '.[].name')" || labels=""
        if documents_only; then
            lint=false tests=false why="Only documents changed."
        elif grep -qx skip-tests <<< "$labels"; then
            tests=false why="Lints only: labelled skip-tests."
        fi
        if grep -qx test-macos <<< "$labels"; then
            macos=true why+=" macOS too: labelled test-macos."
        fi ;;
    push)
        if [[ "$REF" == refs/tags/* ]]; then
            macos=true why="Everything: a release."
        elif passed_already; then
            lint=false tests=false why="These very files passed already."
        elif documents_only; then
            lint=false tests=false why="Only documents changed."
        fi ;;
esac

systems="$(jq -c --argjson tests "$tests" --argjson macos "$macos" \
    'map_values(map(select(if .os | startswith("macos") then $macos else $tests end)))' <<< "${SYSTEMS:-"{}"}")"
printf '%s\n' "lint=$lint" "tests=$tests" "macos=$macos" "systems=$systems" | tee -a "$GITHUB_OUTPUT"
echo "$why" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
