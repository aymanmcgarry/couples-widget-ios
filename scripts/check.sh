#!/bin/bash
# Builds the app and, unless WHAT=build, walks every screen in a simulator. Needs Xcode 26 and XcodeGen.
set -o pipefail
mkdir -p results
xcodegen --quiet || exit 1
FLAGS=(-project Sill.xcodeproj -scheme Sill -derivedDataPath build CODE_SIGNING_ALLOWED=NO)

run() { # name, then the xcodebuild words
  local name=$1; shift
  xcodebuild "$@" > "results/$name.log" 2>&1
  local status=$?
  grep -E "error:|warning: .*(deprecated|unavailable)|Test Case .*(passed|failed)|\*\* " "results/$name.log" | sort -u | head -150 | tee "results/$name.txt"
  return $status
}

if [ "$WHAT" = build ]; then
  run build "${FLAGS[@]}" -destination "generic/platform=iOS Simulator" -configuration Debug build || exit 1
  # The shipping version, without the pretend iCloud.
  run release "${FLAGS[@]}" -destination "generic/platform=iOS" -configuration Release build || exit 1
  if find build/Build/Products/Release-iphoneos/Sill.app -name "demo-*" | grep -q .; then echo "Sample photos are in the release build"; exit 1; fi
else
  # Test purchases only work in the iOS 26.2 simulator, not in 26.3 to 26.5.
  run test "${FLAGS[@]}" -destination "platform=iOS Simulator,name=${DEVICE:-iPhone 17},OS=26.2" ${ONLY:+-only-testing:"$ONLY"} \
    -resultBundlePath results/run.xcresult test
fi
