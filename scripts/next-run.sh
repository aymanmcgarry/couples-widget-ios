#!/bin/bash
# Starts the first line of ci/next-runs.txt that has no results yet for that version or a newer one. One at a time.
R=repos/${GITHUB_REPOSITORY:-aymanmcgarry/couples-widget-ios}
version=$(sed -n 's/^version //p' ci/next-runs.txt)
since=$(gh api "$R/commits/$version" -q .commit.committer.date) || exit 1
runs=$(gh api "$R/actions/workflows/check.yml/runs?per_page=50") || exit 1
echo "$runs" | jq -e '[.workflow_runs[] | select(.status != "completed")] | length > 0' >/dev/null && { echo "A run is already going or waiting."; exit 0; }
# A run that never saves results would be asked for again and again.
[ "$(echo "$runs" | jq --arg since "$since" '[.workflow_runs[] | select(.created_at > $since)] | length')" -ge 40 ] && { echo "Forty runs for this version already. Look at them first."; exit 1; }
while IFS='|' read -r what device os only; do
  [[ "$what" == \#* || "$what" == version* || -z "$what" ]] && continue
  what=$(echo $what) device=$(echo $device) os=$(echo $os) only=$(echo $only)
  branch=check-$(echo "$device-$os" | tr 'A-Z .' 'a-z--' | tr -cd 'a-z0-9-')
  [ "$what" = test ] || branch=$branch-$what
  tested=$(gh api "$R/commits/$branch" -q .commit.message 2>/dev/null | grep -oE '[0-9a-f]{40}') || tested=none
  if [ "$tested" = none ] || ! gh api "$R/compare/$version...$tested" -q .status | grep -qE '^(ahead|identical)$'; then
    echo "Next: $what on $device, iOS $os (last tested: ${tested:0:7})"
    [ -n "$DRY" ] || gh api -X POST "$R/actions/workflows/check.yml/dispatches" -f ref=main -f "inputs[what]=$what" -f "inputs[device]=$device" -f "inputs[os]=$os" -f "inputs[only]=$only"
    exit
  fi
  echo "Done: $what on $device, iOS $os"
done < ci/next-runs.txt
echo "Everything on the list is done."
