#!/bin/bash
# Builds the app and, unless WHAT=build, walks every screen in a simulator. Needs Xcode 26 and XcodeGen.
set -o pipefail
mkdir -p results
python3 scripts/translations.py || exit 1
# Tests use the version with every language. The release build below is made the way it ships.
xcodegen --quiet --spec translated.yml || exit 1
FLAGS=(-project Sill.xcodeproj -scheme Sill -derivedDataPath build CODE_SIGNING_ALLOWED=NO)

run() { # name, minutes, then the xcodebuild words
  local name=$1 minutes=$2; shift 2
  xcodebuild "$@" > "results/$name.log" 2>&1 &
  local job=$!
  # Asking first gives Xcode a chance to finish its results bundle.
  (sleep $((minutes * 60)); echo "Stopped after $minutes minutes" >> "results/$name.log"
    kill -INT $job; sleep 60; kill -TERM $job; sleep 30; kill -KILL $job) > /dev/null 2>&1 &
  local limit=$!
  wait $job
  local status=$?
  kill $limit 2>/dev/null
  grep -E "error:|warning: .*(deprecated|unavailable)|Test Case .*(passed|failed)|Stopped after|\*\* " "results/$name.log" | sort -u | head -150 | tee "results/$name.txt"
  return $status
}

if [ "$WHAT" = build ]; then
  run build 20 "${FLAGS[@]}" -destination "generic/platform=iOS Simulator" -configuration Debug build || exit 1
  for language in es-MX pt-BR ja de fr es it ko zh-Hant ar; do
    ls -d build/Build/Products/Debug-iphonesimulator/Sill.app/{,PlugIns/*.appex/}$language.lproj || { echo "$language is missing from the app"; exit 1; }
  done
  # The shipping version, without the pretend iCloud.
  xcodegen --quiet || exit 1
  run release 20 "${FLAGS[@]}" -destination "generic/platform=iOS" -configuration Release build || exit 1
  if find build/Build/Products/Release-iphoneos/Sill.app -name "demo-*" | grep -q .; then echo "Sample photos are in the release build"; exit 1; fi
  # Nothing hidden: neither the pretend iCloud nor its launch options may be in the app people get.
  if strings -a build/Build/Products/Release-iphoneos/Sill.app/Sill | grep -E "DemoCloud|demoKeep|demoPartner|demoAlerts|demoNow|demoCount|demoBlocked|demoStripes"; then echo "Test code is in the release build"; exit 1; fi
  if ! grep -q translated.yml ci_scripts/ci_post_clone.sh && find build/Build/Products/Release-iphoneos/Sill.app -name "*.lproj" | grep -E "/(es|pt|ja|de|fr|it|ko|zh|ar)[^/]*\.lproj"; then echo "A language that isn't released yet is in the release build"; exit 1; fi
else
  words=()
  for test in $ONLY; do words+=(-only-testing:"$test"); done
  for test in $SKIP; do words+=(-skip-testing:"$test"); done
  phone() {
    xcrun simctl list devices available -j | python3 -c '
import json, sys
name, system = sys.argv[1], "iOS-" + sys.argv[2].replace(".", "-")
print(next((d["udid"] for k, v in json.load(sys.stdin)["devices"].items() if k.endswith(system) for d in v if d["name"] == name), ""))' "${DEVICE:-iPhone 17}" "${OS:-26.2}"
  }
  # A Mac that just started may not know its phones yet, and not every Mac has every phone.
  for try in 1 2 3 4 5 6; do phone=$(phone); [ -n "$phone" ] && break; sleep 10; done
  # Some Macs have the iPhone Duo only with a slightly older iOS 27.
  if [ -z "$phone" ] && [[ "$OS" == 27* ]]; then for older in 27.1 27.0; do
    phone=$(OS=$older phone); [ -n "$phone" ] && { echo "iOS $older instead of $OS" | tee results/older.txt; break; }
  done; fi
  [ -n "$phone" ] || phone=$(xcrun simctl create "${DEVICE:-iPhone 17}" "${DEVICE:-iPhone 17}" "com.apple.CoreSimulator.SimRuntime.iOS-$(echo "${OS:-26.2}" | tr . -)") || exit 1
  xcrun simctl bootstatus "$phone" -b > /dev/null
  FLAGS+=(-destination "platform=iOS Simulator,id=$phone")
  for try in 1 2 3; do
    run compile 15 "${FLAGS[@]}" build-for-testing && break
    grep -q "Unable to find a device" results/compile.log && [ $try -lt 3 ] || exit 1
    sleep 30
  done
  # The keyboard's tip about sliding covers the screen once on a new phone.
  xcrun simctl spawn "$phone" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  if [ "$WHAT" = breaks ]; then
    # ONLY holds the part, such as 1/3.
    python3 scripts/break_screens.py "$phone" "${ONLY:-1/1}" 2>&1 | tee results/breaks.txt
    exit "${PIPESTATUS[0]}"
  fi
  # A full battery and signal, for the store pictures. The clock stays real, because the app shows the time too.
  xcrun simctl status_bar "$phone" override --dataNetwork wifi --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
  # Payments and store pictures first, each in its own part: a part that runs out of time loses all its pictures.
  failed=0
  # On iOS 27 an app that was already running when the very first test store opened never sees it. The next launch does.
  if [[ "$OS" == 27* && ( -z "$ONLY" || "$ONLY" == *PlusStoreTests* || " $ONLY " == *" SillAppTests "* ) ]]; then
    run FirstStore 5 "${FLAGS[@]}" -only-testing:SillAppTests/PlusStoreTests/testPricesComeFromApple test-without-building || true
  fi
  # ArabicTests walks every screen again, so it only runs when asked for by name.
  for part in SillAppTests SillUITests/StoreTests SillUITests/WalkthroughTests SillUITests/DetailTests SillUITests/LanguageTests SillUITests/WindowTests SillUITests/ArabicTests; do
    name=${part#*/}
    only=("${words[@]}")
    if [ -z "$ONLY" ] && [ "$name" = ArabicTests ]; then continue; fi
    if [ "$name" = WindowTests ] && [[ "$DEVICE" != iPad* ]]; then continue; fi
    if [ -z "$ONLY" ]; then only+=(-only-testing:"$part"); elif [[ "$ONLY" != *$part* ]]; then continue
    else only=(); for test in $ONLY; do [[ "$test" == $part* ]] && only+=(-only-testing:"$test"); done
      for test in $SKIP; do only+=(-skip-testing:"$test"); done; fi
    TEST_RUNNER_AUDIT=$AUDIT run "$name" $([ -n "$AUDIT$( [ "$name" = ArabicTests ] && echo 1)" ] && echo 55 || echo 60) "${FLAGS[@]}" "${only[@]}" \
      -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 600 \
      -resultBundlePath "results/$name.xcresult" test-without-building || failed=1
  done
  if [[ "$ONLY" == *ArabicTests* ]]; then
    # The widgets in Arabic, and Apple's own Arabic words for the buttons our texts name.
    run ArabicWidgets 5 "${FLAGS[@]}" -testLanguage ar -testRegion SA -only-testing:SillAppTests/WidgetLookTests -resultBundlePath results/ArabicWidgets.xcresult test-without-building || failed=1
    # The notification as it arrives. The walkthroughs have allowed them, and Apple sends the app's own words.
    app=build/Build/Products/Debug-iphonesimulator/Sill.app
    words=$(plutil -extract "Something new from your person" raw "$app/ar.lproj/Localizable.strings")
    xcrun simctl terminate "$phone" app.sill.couple 2>/dev/null
    echo "{\"aps\":{\"alert\":{\"body\":\"$words\"},\"sound\":\"default\"}}" | xcrun simctl push "$phone" app.sill.couple - || {
      # iOS 27 refuses it when nothing in this run has allowed notifications. testJoin does.
      [[ "$ONLY" == *ArabicTests/* && "$ONLY" != *testJoin* ]] || failed=1; }
    sleep 2
    xcrun simctl io "$phone" screenshot "results/ar notification.png"
    python3 scripts/apple-words.py "$phone" > results/apple-words.txt || true
  fi
  exit $failed
fi
