#!/bin/bash
# Starts the first line of ci/next-runs.txt whose results are older than the newest change on main. One at a time.
R=repos/${GITHUB_REPOSITORY:-aymanmcgarry/couples-widget-ios}
head=$(gh api "$R/commits/main" -q .sha) || exit 1
since=$(gh api "$R/commits/main" -q .commit.committer.date) || exit 1
runs=$(gh api "$R/actions/workflows/check.yml/runs?per_page=50") || exit 1
echo "$runs" | jq -e '[.workflow_runs[] | select(.status != "completed")] | length > 0' >/dev/null && { echo "A run is already going or waiting."; exit 0; }
# A run that never saves results would be asked for again and again.
[ "$(echo "$runs" | jq --arg head "$head" '[.workflow_runs[] | select(.head_sha == $head)] | length')" -ge 12 ] && { echo "Twelve runs for this version already. Look at them first."; exit 1; }
while IFS='|' read -r what device os only; do
  [[ "$what" == \#* || -z "$what" ]] && continue
  what=$(echo $what) device=$(echo $device) os=$(echo $os) only=$(echo $only)
  branch=check-$(echo "$device-$os" | tr 'A-Z .' 'a-z--' | tr -cd 'a-z0-9-')
  [ "$what" = test ] || branch=$branch-$what
  done=$(gh api "$R/commits/$branch" -q .commit.committer.date 2>/dev/null | grep -E '^20') || done=never
  if [ "$done" = never ] || [[ "$done" < "$since" ]]; then
    echo "Next: $what on $device, iOS $os (results: $done)"
    [ -n "$DRY" ] || gh api -X POST "$R/actions/workflows/check.yml/dispatches" -f ref=main -f "inputs[what]=$what" -f "inputs[device]=$device" -f "inputs[os]=$os" -f "inputs[only]=$only"
    exit
  fi
  echo "Done: $what on $device, iOS $os"
done < ci/next-runs.txt
echo "Everything on the list is done."
