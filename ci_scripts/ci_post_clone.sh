#!/bin/sh
# Apple's Xcode Cloud runs this first. Release builds are made there only, so the signing key stays with Apple.
set -e
brew install --quiet xcodegen
cd "$CI_PRIMARY_REPOSITORY_PATH"
if [ "$CI_XCODEBUILD_ACTION" = archive ]; then bash scripts/preflight.sh; fi
xcodegen
