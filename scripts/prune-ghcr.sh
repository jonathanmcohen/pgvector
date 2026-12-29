#!/usr/bin/env bash
# prune-ghcr.sh
# Delete orphaned GHCR versions for the pgvector package, keeping everything that
# any live tag still references.
#
# Why this is needed: builds are not bit-reproducible, so every same-version
# republish mints new digests and strands the previous ones. The package
# accumulates untagged versions indefinitely.
#
# Why it is NOT wired into CI: deleting versions of a USER-scoped package hits
# /user/packages/... which requires a user token carrying delete:packages.
# GITHUB_TOKEN cannot do it, and adding a PAT would violate the token-only
# constraint (E7). So this is run by hand:
#
#   gh auth refresh -h github.com -s read:packages,delete:packages
#   scripts/prune-ghcr.sh            # dry run, prints what WOULD go
#   scripts/prune-ghcr.sh --apply    # actually delete
#
# DANGER this script exists to avoid: GitHub's "delete untagged versions" button
# removes the per-arch CHILD manifests of a multi-arch image. They are untagged
# but referenced by the tagged index, so deleting them breaks the published tags.
# The keep-set below is built from what each tag actually references.
#
# Cosign stores each signature and SBOM under a tag named after the image it
# belongs to: sha256-<digest>.sig and .att. Those go when their image goes.
#
# BEFORE --apply, check two things this script cannot see:
#   - No publish is running. A new image has no tag until it is signed.
#   - No container still needs an old image. A deleted image cannot be pulled
#     again. Look for the digest of each running container in the list below:
#       docker inspect <container> --format '{{range .RepoDigests}}{{.}}{{end}}'
#
# Exit codes: 0 ok, 1 error.

set -euo pipefail

OWNER="${OWNER:-jonathanmcohen}"
PACKAGE="${PACKAGE:-pgvector}"
IMAGE="ghcr.io/${OWNER}/${PACKAGE}"
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1

command -v gh >/dev/null || { echo "gh is required" >&2; exit 1; }
command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }
command -v docker >/dev/null || { echo "docker (with buildx) is required" >&2; exit 1; }

echo "==> Collecting versions for ${IMAGE}"
versions_json="$(gh api "/users/${OWNER}/packages/container/${PACKAGE}/versions?per_page=100" --paginate)"
total="$(echo "$versions_json" | jq -s 'add | length')"
echo "    ${total} versions on GHCR"

tags="$(echo "$versions_json" | jq -sr 'add | .[].metadata.container.tags[]?' | sort -u)"
echo "    $(echo "$tags" | grep -c . || true) tags"

# A signature or SBOM tag, as opposed to a tag people pull.
COSIGN_TAG='^sha256-[0-9a-f]{64}[.](sig|att)$'

# Keep-set: every digest a live tag resolves to, plus every manifest that index
# references, including the unknown/unknown buildx attestation manifests.
#
# The index digest is taken from the GHCR API itself (version .name), NOT computed
# locally: `imagetools inspect --raw` normalises the JSON, so sha256sum of its
# output does NOT match the registry's stored digest. Computing it that way marks
# live indexes as orphans and would delete published tags.
echo "==> Building keep-set from what each tag references"
live="$(echo "$versions_json" | jq -sr --arg cosign "$COSIGN_TAG" '
  add | .[] | select(any(.metadata.container.tags[]?; test($cosign) | not)) | .name')"
[ -n "$live" ] || { echo "FATAL: no live tags found" >&2; exit 1; }

keep="$live"
while IFS= read -r digest; do
  # This lookup MUST fail loudly. Without its children in the keep-set, a live
  # image would be reported as an orphan and, under --apply, deleted.
  if ! raw="$(docker buildx imagetools inspect --raw "${IMAGE}@${digest}")"; then
    echo "FATAL: could not inspect ${IMAGE}@${digest}." >&2
    echo "       Aborting rather than treating its children as orphans." >&2
    exit 1
  fi
  keep+=$'\n'"$(printf '%s' "$raw" | jq -r '.manifests[]?.digest // empty')"
done <<<"$live"

keep="$(printf '%s\n' "$keep" | sort -u)"
echo "    $(printf '%s\n' "$keep" | grep -c . || true) digests protected"

# Orphaned: outside the keep-set, and with no tags, or only the signature and
# SBOM tags of images that are outside the keep-set too.
echo "==> Determining orphans"
orphans="$(echo "$versions_json" | jq -s --arg keep "$keep" --arg cosign "$COSIGN_TAG" '
  ($keep | split("\n") | map(select(length > 0) | {(.): true}) | add) as $kept
  | add
  | map(select(
      ($kept[.name] | not)
      and all(.metadata.container.tags[]?;
              test($cosign) and ($kept["sha256:" + .[7:71]] | not))
    ))
  | map({id, name, tags: .metadata.container.tags, created: .created_at[0:10]})')"

count="$(echo "$orphans" | jq 'length')"
echo "    ${count} orphaned versions"

if [ "$count" -eq 0 ]; then echo "==> Nothing to prune."; exit 0; fi
# `|| true` is required: under `set -o pipefail`, `head -40` closes the pipe once
# it has its 40 lines, jq dies on SIGPIPE, and the pipeline returns 141.
echo "$orphans" | jq -r '.[] | "    \(.created)  \(.name)  \(.tags[0] // "" | if . == "" then "" else "signature or SBOM" end)"' \
  | { if [ "$APPLY" -eq 0 ]; then cat; else head -40; fi; } || true

if [ "$APPLY" -eq 0 ]; then
  echo
  echo "==> DRY RUN. Re-run with --apply to delete these ${count} versions."
  exit 0
fi

echo "==> Deleting ${count} versions"
fail=0
while IFS= read -r id; do
  gh api -X DELETE "/user/packages/container/${PACKAGE}/versions/${id}" >/dev/null 2>&1 \
    || { echo "    FAILED id=${id}" >&2; fail=$((fail+1)); }
done < <(echo "$orphans" | jq -r '.[].id')
echo "==> Done. ${fail} failures."
[ "$fail" -eq 0 ] || exit 1
