#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Stands in for `gh api` in the tests of the scripts that ask GitHub: it
# answers a GET of repos/owner/repo/PATH from the file $STATE/PATH (its slashes
# as dashes, without the query), one line of JSON per answer: the first is
# dropped while more follow. No file is a 404. A POST is logged in $STATE/log
# with its token, and refused while $STATE/refuse exists.
set -euo pipefail
[[ "$1" == api ]] || { echo "unexpected gh $*" >&2; exit 1; }
shift
method=GET filter=. path=""
while (( $# )); do
    case "$1" in
        --paginate) shift ;;
        --jq) filter="$2"; shift 2 ;;
        -X) method="$2"; shift 2 ;;
        -f|-F) shift 2 ;;
        *) path="$1"; shift ;;
    esac
done
path="${path#repos/owner/repo/}"
if [[ "$method" == POST ]]; then
    echo "$path $GH_TOKEN" >> "$STATE/log"
    [[ ! -e "$STATE/refuse" ]] || exit 1
    # The only POST with an answer: a workflow started by hand.
    [[ "$path" != */dispatches ]] || jq -r "$filter" <<< '{"workflow_run_id": 500}'
    exit 0
fi
file="${path%%\?*}"
file="$STATE/${file//\//-}"
[[ -e "$file" ]] || { echo '{"message": "Not Found"}'; exit 1; }
# The file moves on before the answer is out: whoever reads it may ask again
# at once, and two calls would each drop a line.
answer="$(head -n 1 "$file")"
if (( $(wc -l < "$file") > 1 )); then sed -i 1d "$file"; fi
jq -r "$filter" <<< "$answer"
