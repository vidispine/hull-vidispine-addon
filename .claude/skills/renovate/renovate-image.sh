#!/usr/bin/env bash
# Print the Renovate image that .github/workflows/renovate.yml runs, without pulling it:
#   <tag> <exact version> <created> <age in days>      e.g. "44 44.264.1 2026-11-26T15:39:16Z 7"
# The tag is the workflow's `renovate-version` input or, if unset, the default in action.yml of the
# pinned renovatebot/github-action commit. Needs git, gh and docker buildx (registry reads only).
set -euo pipefail

WF="$(git rev-parse --show-toplevel)/.github/workflows/renovate.yml"
TAG=$(sed -nE "s/^[[:space:]]*renovate-version:[[:space:]]*['\"]?([^'\" ]+).*/\1/p" "$WF" | head -1)
if [ -z "$TAG" ]; then
  REF=$(grep -oE 'renovatebot/github-action@[0-9a-f]{40}' "$WF" | head -1 | cut -d@ -f2)
  TAG=$(gh api "repos/renovatebot/github-action/contents/action.yml?ref=$REF" --jq .content | base64 -d \
    | sed -n '/^  renovate-version:/,/^  [a-z-]*:$/p' \
    | sed -nE "s/^[[:space:]]*default:[[:space:]]*['\"]?([^'\" ]+).*/\1/p" | head -1)
fi
[ -n "$TAG" ] || { echo "ERROR: no Renovate version found in $WF or its action" >&2; exit 1; }

# Go template: "2006-01-02T15:04:05Z" is Go's time layout (reference time), not a date. It prints the
# creation time as e.g. 2026-11-26T15:39:16Z, which `date -d` parses.
INFO=$(docker buildx imagetools inspect "ghcr.io/renovatebot/renovate:$TAG" \
  --format '{{with index .Image "linux/amd64"}}{{.Created.UTC.Format "2006-01-02T15:04:05Z"}} {{index .Config.Labels "org.opencontainers.image.version"}}{{end}}')
read -r CREATED VERSION <<< "$INFO"
AGE=$(( ( $(date +%s) - $(date -d "$CREATED" +%s) ) / 86400 ))
echo "$TAG $VERSION $CREATED $AGE"
