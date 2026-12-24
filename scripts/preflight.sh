#!/bin/bash
# Run before uploading to Apple. Fails while anything is still a placeholder.
cd "$(dirname "$0")/.." || exit 1
if grep -n '= "\[' Shared/AppInfo.swift; then echo "Fill in the values above first."; exit 1; fi
waiting=$(grep -l "MonthlySet(frame:" Later/Core/*.swift | wc -l)
if [ "$waiting" -lt 2 ]; then echo "Only $waiting months of new frames and ideas are waiting in Later/. Keep at least 2."; exit 1; fi
if grep -q translated.yml ci_scripts/ci_post_clone.sh && ! python3 scripts/translations.py release; then exit 1; fi
if grep -q "aps-environment: development" project.yml; then echo "Note: Xcode switches alerts to production when it exports for the App Store."; fi
echo "Ready."
