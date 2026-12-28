#!/usr/bin/env python3
"""Takes over the texts of every photographed screen from a check on iPhone 17 with iOS 26.2 (see UITests/ScreenWords.swift).

    python3 scripts/screens.py RESULTS       writes UITests/Screens/iphone-17.json and prints what changed. Read it before committing.
"""
import glob, json, sys

LIST = "UITests/Screens/iphone-17.json"
old = json.load(open(LIST, encoding="utf-8"))
new = dict(old)
for path in glob.glob(sys.argv[1] + "/screens *.json"):
    new.update(json.load(open(path, encoding="utf-8")))
for picture in sorted(new):
    for sign, lines in (("-", set(old.get(picture, [])) - set(new[picture])), ("+", set(new[picture]) - set(old.get(picture, [])))):
        for line in sorted(lines):
            print(f"{picture} {sign} {line}")
with open(LIST, "w", encoding="utf-8") as file:
    json.dump({picture: new[picture] for picture in sorted(new)}, file, ensure_ascii=False, indent=1)
    file.write("\n")
