#!/bin/bash
# Run before uploading to Apple. Fails while anything is still a placeholder.
cd "$(dirname "$0")/.." || exit 1
if grep -n '= "\[' Shared/AppInfo.swift; then echo "Fill in the values above first."; exit 1; fi
if grep -q "aps-environment: development" project.yml; then echo "Note: Xcode switches alerts to production when it exports for the App Store."; fi
echo "Ready."
