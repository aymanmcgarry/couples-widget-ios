#!/bin/bash
# Puts the short logs and the screen pictures on a branch named after the device.
BRANCH=check-$(echo "${DEVICE:-iphone}-$OS" | tr 'A-Z .' 'a-z--' | tr -cd 'a-z0-9-')
case "$WHAT" in breaks|build) BRANCH=$BRANCH-$WHAT;; esac
mkdir -p out
cp results/*.txt results/*.png out/ 2>/dev/null
tail -c 60000 results/*.log > out/last-lines.txt 2>/dev/null
for bundle in results/*.xcresult; do
  [ -d "$bundle" ] || continue
  rm -rf shots
  xcrun xcresulttool export attachments --path "$bundle" --output-path shots || continue
  python3 - <<'P'
import json, os, re, subprocess
for test in json.load(open("shots/manifest.json")):
    for shot in test["attachments"]:
        name = re.sub(r"_\d+_[0-9A-F-]{36}(\.\w+)$", r"\1", shot["suggestedHumanReadableName"])
        if name.endswith((".txt", ".json")):
            os.replace(f"shots/{shot['exportedFileName']}", "out/" + name)
        elif name.startswith(("Store ", "small ")):
            os.replace(f"shots/{shot['exportedFileName']}", "out/" + name)
        elif name.endswith((".png", ".heic")):
            subprocess.run(["sips", "-s", "format", "jpeg", "-Z", "1300", f"shots/{shot['exportedFileName']}", "--out", "out/" + os.path.splitext(name)[0] + ".jpg"], stdout=subprocess.DEVNULL)
P
done
cd out && git init -q -b "$BRANCH" && git add -A
git -c user.name=check -c user.email=check@localhost commit -qm "Results for $GITHUB_SHA"
git push -qf "https://x-access-token:${GITHUB_TOKEN:-$(git -C .. config --get http.https://github.com/.extraheader | sed 's/.*basic //' | base64 -d | cut -d: -f2)}@github.com/$GITHUB_REPOSITORY" "$BRANCH"
