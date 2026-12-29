#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Tries scripts/ci/plan.sh on every kind of run: what it tests, what it
# leaves out, and that it tests when GitHub doesn't answer. Run by CI.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cp "$here/gh-stand-in.sh" "$work/bin/gh"
export PATH="$work/bin:$PATH" GH_TOKEN=token REPO=owner/repo WORKFLOW=ci.yml
export SYSTEMS='{"test": [
    {"name": "Linux", "os": "ubuntu-24.04"}, {"name": "ARM", "os": "ubuntu-24.04-arm", "extra": true},
    {"name": "Windows", "os": "windows-2025"}, {"name": "macOS", "os": "macos-15"}]}'

new() { export STATE; STATE="$(mktemp -d "$work/state.XXX")"; }
files() { jq -nc '[$ARGS.positional[] | {filename: .}]' --args "$@"; }
# expect NAME "LINT LINUX WINDOWS MACOS DEB-ONLY SYSTEMS" VARIABLE=VALUE...: the
# plan's answer, SYSTEMS being the names left in the matrix.
expect() {
    local name="$1" want="$2" got
    shift 2
    env GITHUB_OUTPUT="$STATE/output" GITHUB_STEP_SUMMARY=/dev/null "$@" "$here/../scripts/ci/plan.sh" > "$STATE/out" 2>&1 \
        || { cat "$STATE/out"; echo "FAILED: $name"; exit 1; }
    got="$(sed -n 's/^\(lint\|linux\|windows\|macos\|deb_only\)=//p' "$STATE/output" | paste -sd ' ')"
    got+=" $(sed -n 's/^systems=//p' "$STATE/output" | jq -r '[.test[].name] | join("+")')"
    [[ "$got" == "$want" ]] || { cat "$STATE/out"; echo "FAILED: $name: got \"$got\", not \"$want\""; exit 1; }
}
pr() {  # NAME WANT LABELS FILES...
    local name="$1" want="$2" labels="$3"
    shift 3
    new
    jq -Rc 'split(" ") | map({name: .})' <<< "$labels" > "$STATE/issues-7-labels"
    files "$@" > "$STATE/pulls-7-files"
    expect "$name" "$want" EVENT=pull_request REF=refs/pull/7/merge PR=7
}
linux="true true false false true Linux"
nothing="false false false false true "
everything="true true true true false Linux+ARM+Windows+macOS"

pr "code" "$linux" "" src/lib.rs docs/design.md
pr "documents" "$nothing" "" README.md docs/manual/src/install.md CHANGELOG.md .github/dependabot.yml
pr "the Features page" "$linux" "" docs/manual/src/features.md
pr "the plugin template" "$linux" "" docs/plugins/template/src/lib.rs
pr "a test's own document" "$linux" "" fixtures/reference/README.md
pr "a workflow" "$linux" "" .github/workflows/ci.yml
pr "skip-tests" "true false false false true " "dependencies skip-tests" src/lib.rs
pr "test-macos" "true true false true true Linux+macOS" test-macos src/lib.rs
pr "both labels" "true true true true true Linux+Windows+macOS" "test-windows test-macos" src/lib.rs
pr "documents and test-macos" "false false false true true macOS" test-macos README.md
pr "a label that only looks like one" "$linux" "no-skip-tests" src/lib.rs

new
echo '[]' > "$STATE/issues-7-labels"
echo '[{"filename": "docs/old.md", "previous_filename": "src/lib.rs"}]' > "$STATE/pulls-7-files"
expect "code moved to the documents" "$linux" EVENT=pull_request REF=refs/pull/7/merge PR=7
new
expect "a pull request GitHub says nothing about" "$linux" EVENT=pull_request REF=refs/pull/7/merge PR=7

runs() {  # TREE EVENT REPOSITORY: one earlier run that passed
    jq -nc --arg tree "$1" --arg event "$2" --arg repo "$3" \
        '{workflow_runs: [{event: $event, head_commit: {tree_id: $tree}, head_repository: {full_name: $repo}}]}' \
        > "$STATE/actions-workflows-ci.yml-runs"
}
push=(EVENT=push REF=refs/heads/develop BEFORE=aaa AFTER=bbb TREE=tree)
code() { files src/lib.rs | jq -c '{files: .}' > "$STATE/compare-aaa...bbb"; }

new; code; runs tree pull_request owner/repo
expect "a push of a tree that passed" "$nothing" "${push[@]}"
new; code; runs other pull_request owner/repo
expect "a push of another tree" "$linux" "${push[@]}"
new; code; runs tree workflow_dispatch owner/repo
expect "a tree that passed by hand only" "$linux" "${push[@]}"
new; code; runs tree pull_request stranger/repo
expect "a tree that passed in a fork" "$linux" "${push[@]}"
new; runs other push owner/repo; files README.md | jq -c '{files: .}' > "$STATE/compare-aaa...bbb"
expect "a push of documents" "$nothing" "${push[@]}"
new; runs other push owner/repo
jq -nc '{files: [range(300) | {filename: "docs/\(.).md"}]}' > "$STATE/compare-aaa...bbb"
expect "a push of more files than GitHub lists" "$linux" "${push[@]}"
new
expect "a push GitHub says nothing about" "$linux" "${push[@]}"

new; runs tree push owner/repo
expect "a release" "$everything" EVENT=push REF=refs/tags/v1.0.0 TREE=tree
expect_by_hand() { new; expect "$1" "$2" EVENT=workflow_dispatch REF=refs/heads/develop ASKED="$3"; }
expect_by_hand "by hand" "true true false false false Linux+ARM" linux
expect_by_hand "by hand, no such input" "true true false false false Linux+ARM" ""
expect_by_hand "by hand, macOS" "false false false true false macOS" macos
expect_by_hand "the pre-flight" "$everything" "linux windows macos"
new
if env GITHUB_OUTPUT="$STATE/output" EVENT=workflow_dispatch REF=refs/heads/develop ASKED="linux mac" "$here/../scripts/ci/plan.sh" > /dev/null; then
    echo "FAILED: a system there isn't"; exit 1
fi

echo "plan: all cases passed"
