#!/usr/bin/env bash
# report-run.sh fail|ok <title>
# Keep one open issue per failing workflow. Runs inside GitHub Actions.
#   fail  comment on the open issue with this title, or open it
#   ok    close the open issue with this title, if there is one
# Requires: gh, jq, GH_TOKEN with issues: write and actions: read.
set -euo pipefail

STATUS="${1:?usage: report-run.sh fail|ok <title>}"
TITLE="${2:?usage: report-run.sh fail|ok <title>}"
RUN_URL="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"

issue="$(gh issue list --repo "$GITHUB_REPOSITORY" --state open --label automated --limit 100 --json number,title \
  | jq -r --arg t "$TITLE" '[.[] | select(.title == $t)][0].number // empty')"

case "$STATUS" in
  ok)
    [ -n "$issue" ] || { echo "no open issue to close"; exit 0; }
    gh issue close "$issue" --repo "$GITHUB_REPOSITORY" --comment "Working again: ${RUN_URL}"
    ;;
  fail)
    jobs="$(gh run view "$GITHUB_RUN_ID" --repo "$GITHUB_REPOSITORY" --json jobs \
      --jq '.jobs[] | select(.conclusion | IN("failure", "cancelled", "timed_out")) | "- " + .name' || true)"
    body="$(printf 'This run failed: %s\n\n%s' "$RUN_URL" "$jobs")"
    if [ -n "$issue" ]; then
      gh issue comment "$issue" --repo "$GITHUB_REPOSITORY" --body "$body"
    else
      gh issue create --repo "$GITHUB_REPOSITORY" --title "$TITLE" --label automated \
        --body "$(printf '%s\n\nLater failures are added as comments. This issue closes when a run succeeds.\n\ncc @%s' "$body" "$GITHUB_REPOSITORY_OWNER")"
    fi
    ;;
  *) echo "usage: report-run.sh fail|ok <title>" >&2; exit 1 ;;
esac
