#!/bin/bash
# The lines of ci/next-runs.txt that have no results yet for that version or a newer one, as a list for .github/workflows/list.yml.
R=repos/${GITHUB_REPOSITORY:-aymanmcgarry/couples-widget-ios}
version=$(sed -n 's/^version //p' ci/next-runs.txt)
while IFS='|' read -r what device os only; do
  [[ "$what" == \#* || "$what" == version* || -z "$what" ]] && continue
  what=$(echo $what) device=$(echo $device) os=$(echo $os) only=$(echo $only)
  branch=check-$(echo "$device-$os" | tr 'A-Z .' 'a-z--' | tr -cd 'a-z0-9-')
  [ "$what" = test ] || branch=$branch-$what
  tested=$(gh api "$R/commits/$branch" -q .commit.message 2>/dev/null | grep -oE '[0-9a-f]{40}') || tested=none
  [ "$tested" != none ] && gh api "$R/compare/$version...$tested" -q .status | grep -qE '^(ahead|identical)$' && continue
  jq -nc --arg what "$what" --arg device "$device" --arg os "$os" --arg only "$only" '{$what, $device, $os, $only}'
done < ci/next-runs.txt | jq -sc .
