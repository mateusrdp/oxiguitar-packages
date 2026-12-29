#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Mateus Rocha de Paula and the OxiGuitar contributors
#
# Prints a token of the GitHub App "OxiGuitar Release" for OWNER/REPO that may
# start workflows and run their jobs again (Actions: write), good for an hour.
#
# Environment: OWNER, REPO, RELEASE_APP_ID, RELEASE_APP_KEY; GITHUB_API
# (default https://api.github.com) is for the tests.

set -euo pipefail
: "${OWNER:?}" "${REPO:?}" "${RELEASE_APP_ID:?}" "${RELEASE_APP_KEY:?}"
api="${GITHUB_API:-https://api.github.com}"

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

now="$(date +%s)"
header="$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)"
payload="$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' $((now - 60)) $((now + 540)) "$RELEASE_APP_ID" | b64url)"
signature="$(printf '%s.%s' "$header" "$payload" \
    | openssl dgst -sha256 -sign <(printf '%s\n' "$RELEASE_APP_KEY") | b64url)"
jwt="$header.$payload.$signature"
installation="$(curl -fsS -H "Authorization: Bearer $jwt" -H 'Accept: application/vnd.github+json' \
    "$api/repos/$OWNER/$REPO/installation" | jq -er .id)"
jq -n --arg repo "$REPO" '{repositories: [$repo], permissions: {actions: "write"}}' \
    | curl -fsS -X POST -H "Authorization: Bearer $jwt" -H 'Accept: application/vnd.github+json' \
        --data @- "$api/app/installations/$installation/access_tokens" \
    | jq -er .token
