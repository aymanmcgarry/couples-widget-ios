#!/bin/bash
# Run before uploading to Apple. Fails while anything is still a placeholder.
cd "$(dirname "$0")/.." || exit 1
if grep -n '= "\[' Shared/AppInfo.swift; then echo "Fill in the values above first."; exit 1; fi
last=$(grep -o 'MonthlySet(year: [0-9]*, month: [0-9]*' Core/Monthly.swift | tail -1 | sed -E 's/.*year: ([0-9]+), month: ([0-9]+)/\1 \2/')
left=$(echo "$last $(date '+%Y %m')" | awk '{ print ($1 * 12 + $2) - ($3 * 12 + $4) }')
if [ "$left" -lt 5 ]; then echo "Only $left months of new frames and ideas are left after this one. Add more to Core/Monthly.swift."; exit 1; fi
if grep -q translated.yml ci_scripts/ci_post_clone.sh && ! python3 scripts/translations.py release; then exit 1; fi
if grep -q "aps-environment: development" project.yml; then echo "Note: Xcode switches alerts to production when it exports for the App Store."; fi
echo "Ready."
