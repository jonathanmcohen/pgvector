#!/usr/bin/env bash
# check-upstream.sh
# Compare manifest.json with upstream: the current postgres:<major>-alpine
# digests and the latest pgvector release tag. If anything changed, rewrite
# manifest.json and re-render the variant Dockerfiles.
#
# A new MAJOR pgvector version can change defaults, so it is never part of a
# normal run. Run with ALLOW_MAJOR=1 to bump only that; the workflow opens a
# separate pull request for it, which the maintainer merges.
#
# Exit codes:
#   0  no drift  (manifest unchanged)
#   10 drift     (manifest.json and the files made from it updated; caller
#                should open a PR)
#   1  error
#
# Stdout: a human-readable summary of what changed (used as PR body).
# Requires: jq, curl.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="${REPO_ROOT}/manifest.json"
ALLOW_MAJOR="${ALLOW_MAJOR:-0}"

command -v jq   >/dev/null || { echo "error: jq is required" >&2; exit 1; }
command -v curl >/dev/null || { echo "error: curl is required" >&2; exit 1; }

# --- pgvector: the project publishes lightweight tags, not GitHub Release
#     objects, so /releases/latest 404s. Use the tags API. ---
gh_curl() {
  # Use GITHUB_TOKEN when present (CI) to avoid the low anonymous rate limit.
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    curl -fsSL -H "Authorization: Bearer ${GITHUB_TOKEN}" "$@"
  else
    curl -fsSL "$@"
  fi
}

# Every stable pgvector version, oldest first.
pgvector_versions() {
  gh_curl "https://api.github.com/repos/pgvector/pgvector/tags?per_page=100" \
    | jq -r '.[].name' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | sed 's/^v//' \
    | sort -t. -k1,1n -k2,2n -k3,3n
}

# Put a pgvector version, and the commit its tag points at, in new_manifest.
set_pgvector() {
  local commit
  commit="$(gh_curl "https://api.github.com/repos/pgvector/pgvector/commits/v$1" | jq -r '.sha')"
  [[ "$commit" =~ ^[0-9a-f]{40}$ ]] || { echo "error: could not resolve the commit of pgvector v$1" >&2; exit 1; }
  new_manifest="$(jq --arg v "$1" --arg c "$commit" '.pgvector = $v | .pgvector_commit = $c' <<<"$new_manifest")"
}

# --- postgres alpine: current multi-arch index digest per major. ---
alpine_digest() {
  local major="$1"
  local token
  token="$(curl -fsSL \
    "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/postgres:pull" \
    | jq -r '.token')"
  curl -fsSL -o /dev/null -D - \
    -H "Authorization: Bearer ${token}" \
    -H "Accept: application/vnd.oci.image.index.v1+json" \
    -H "Accept: application/vnd.docker.distribution.manifest.list.v2+json" \
    -I "https://registry-1.docker.io/v2/library/postgres/manifests/${major}-alpine" \
    | tr -d '\r' \
    | awk 'tolower($1) == "docker-content-digest:" { print $2 }'
}

# --- the Alpine release the <major>-alpine tag ships. Informational only: the
#     digest above is the real lock, so a failure here must not stop the run. ---
alpine_version() {
  local major="$1"
  curl -fsSL "https://hub.docker.com/v2/repositories/library/postgres/tags?page_size=100&name=${major}-alpine3" \
    | jq -r '.results[].name' \
    | grep -oE "^${major}-alpine3\.[0-9]+$" \
    | sed 's/^.*-alpine//' \
    | sort -t. -k1,1n -k2,2n \
    | tail -1
}

cur_pgvector="$(jq -r '.pgvector' "$MANIFEST")"
cur_major="${cur_pgvector%%.*}"
versions="$(pgvector_versions)"
[ -n "$versions" ] || { echo "error: could not resolve the pgvector tags" >&2; exit 1; }
newest="$(tail -1 <<<"$versions")"

new_manifest="$(cat "$MANIFEST")"
changed=0
summary=""

if [ "$ALLOW_MAJOR" = "1" ]; then
  if [ "${newest%%.*}" -gt "$cur_major" ]; then
    changed=1
    set_pgvector "$newest"
    summary+="- pgvector: \`${cur_pgvector}\` -> \`${newest}\` (major version)"$'\n'
  fi
else
  same_major="$(grep -E "^${cur_major}\." <<<"$versions" | tail -1)"
  if [ "$same_major" != "$cur_pgvector" ]; then
    changed=1
    set_pgvector "$same_major"
    summary+="- pgvector: \`${cur_pgvector}\` -> \`${same_major}\`"$'\n'
  fi

  for major in $(jq -r '.pg_majors[]' "$MANIFEST"); do
    cur="$(jq -r --arg m "$major" '.alpine_digests[$m] // ""' "$MANIFEST")"
    new="$(alpine_digest "$major")"
    [ -n "$new" ] || { echo "error: could not resolve digest for postgres:${major}-alpine" >&2; exit 1; }
    [ "$new" != "$cur" ] || continue

    changed=1
    cur_av="$(jq -r --arg m "$major" '.alpine_versions[$m] // "?"' "$MANIFEST")"
    new_av="$(alpine_version "$major" || true)"
    new_av="${new_av:-$cur_av}"
    new_manifest="$(jq --arg m "$major" --arg d "$new" --arg a "$new_av" \
      '.alpine_digests[$m] = $d | .alpine_versions[$m] = $a' <<<"$new_manifest")"
    alpine="alpine ${new_av}"
    [ "$new_av" = "$cur_av" ] || alpine="alpine ${cur_av} -> ${new_av}"
    summary+="- postgres:${major}-alpine: digest \`${cur:0:19}...\` -> \`${new:0:19}...\` (${alpine})"$'\n'
  done

  new_manifest="$(jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '.last_checked_utc = $now' <<<"$new_manifest")"
fi

if [ "$changed" -eq 0 ]; then
  echo "no upstream drift: manifest.json is current"
  exit 0
fi

printf '%s\n' "$new_manifest" > "$MANIFEST"

# Re-render the variant Dockerfiles and the tags in the examples.
"${REPO_ROOT}/scripts/render-dockerfiles.sh" >/dev/null

echo "UPSTREAM DRIFT DETECTED"
echo
echo "$summary"
exit 10
