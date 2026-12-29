#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Decides what a workflow run has to test, and writes it to $GITHUB_OUTPUT.
# Used by plan.yml, which the workflows of every repository call first.
#
#   lint      true or false: the lints, which also compile the code
#   linux, windows, macos
#             true or false: the tests and builds for that system
#   deb_only  true or false: of the packages, only a .deb for x86_64
#   systems   $SYSTEMS (matrices by name, each a list of objects with an `os`)
#             without the entries that are not wanted. An entry with
#             "extra": true is wanted only when deb_only is false.
#
# The rules (Mateus, 29 Dec 2026):
#   - Pull requests and pushes: Linux, the one system he tries by hand, and at
#     most a .deb. Nothing at all for documents, or for a push whose files
#     passed this same workflow already: a squash merge, or main and develop
#     after a release, is the very tree that was tested before it.
#   - Everything, on every system, before a release: the Release button starts
#     the workflows by hand for it, on develop, while faults can still be fixed
#     (scripts/release/preflight.sh). And again for the tag, which is the release.
#   - Whatever else is asked for: started by hand, the systems named; on a pull
#     request, the labels test-windows and test-macos. GitHub is short of Macs,
#     and cancels a job that gets none in 15 minutes.
#   - Lints only for a pull request labelled skip-tests. The pre-flight tests
#     everything whatever the label said.
# Anything that can't be found out counts as a reason to test.
#
# Labels are read from GitHub and not from the event, which stays as it was
# when a run is started again: add a label, then "Re-run all jobs".
#
# Environment: GH_TOKEN, REPO (owner/name), EVENT, REF, WORKFLOW (the calling
# workflow's file name); PR (number), BEFORE and AFTER (a push's commits), TREE
# (a push's tree), ASKED (the `systems` input: linux, windows, macos, as many as
# wanted), SYSTEMS (JSON), as far as the event has them.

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
# repository. A run started by hand doesn't count: it may have left Linux out.
passed_already() {
    local passed
    [[ -n "${TREE:-}" ]] || return 1
    passed="$(gh api "repos/$REPO/actions/workflows/$WORKFLOW/runs?status=success&per_page=100" \
        | jq --arg tree "$TREE" --arg repo "$REPO" 'any(.workflow_runs[];
            .head_commit.tree_id == $tree and .head_repository.full_name == $repo
            and (.event == "push" or .event == "pull_request"))')" || return 1
    [[ "$passed" == true ]]
}

lint=true linux=true windows=false macos=false deb_only=true why="Linux."
case "$EVENT" in
    workflow_dispatch)
        linux=false deb_only=false
        for system in ${ASKED:-linux}; do
            case "$system" in
                linux) linux=true ;;
                windows) windows=true ;;
                macos) macos=true ;;
                *) echo "::error::systems: \"$system\" is not linux, windows or macos"; exit 1 ;;
            esac
        done
        lint="$linux" why="As asked: ${ASKED:-linux}." ;;
    pull_request)
        labels="$(gh api "repos/$REPO/issues/$PR/labels" --jq '.[].name')" || labels=""
        if documents_only; then
            lint=false linux=false why="Nothing: only documents changed."
        elif grep -qx skip-tests <<< "$labels"; then
            linux=false why="Lints only: labelled skip-tests."
        fi
        if grep -qx test-windows <<< "$labels"; then windows=true why+=" Windows too: labelled test-windows."; fi
        if grep -qx test-macos <<< "$labels"; then macos=true why+=" macOS too: labelled test-macos."; fi ;;
    push)
        if [[ "$REF" == refs/tags/* ]]; then
            windows=true macos=true deb_only=false why="Everything: a release."
        elif passed_already; then
            lint=false linux=false why="Nothing: these very files passed already."
        elif documents_only; then
            lint=false linux=false why="Nothing: only documents changed."
        fi ;;
esac

systems="$(jq -c --argjson ubuntu "$linux" --argjson windows "$windows" --argjson macos "$macos" --argjson deb_only "$deb_only" '
    {$ubuntu, $windows, $macos} as $wanted
    | map_values(map(select($wanted[.os | split("-")[0]] and ((.extra and $deb_only) | not))))' <<< "${SYSTEMS:-"{}"}")"
printf '%s\n' "lint=$lint" "linux=$linux" "windows=$windows" "macos=$macos" "deb_only=$deb_only" "systems=$systems" \
    | tee -a "$GITHUB_OUTPUT"
echo "$why" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
