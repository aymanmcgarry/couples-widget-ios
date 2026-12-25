"""Prints Apple's Arabic for the buttons and settings our texts name, from the simulator's own files."""
import json, pathlib, plistlib, subprocess, sys

WORDS = {"Edit", "Add Widget", "Edit Home Screen", "Sensitive Content Warning", "Photos", "Files", "Settings", "Notifications",
         "Save Image", "Save to Files", "Share", "Subscriptions", "Widgets", "Allow", "Done", "Home Screen", "Lock Screen", "Privacy & Security"}
phone = sys.argv[1]
runtimes = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "-j"]))
system = next(name for name, phones in runtimes["devices"].items() if any(p["udid"] == phone for p in phones))
root = pathlib.Path(next(r["runtimeRoot"] for r in runtimes["runtimes"] if r["identifier"] == system))


def read(path):
    try:
        return plistlib.loads(path.read_bytes())
    except Exception:
        try:
            return plistlib.loads(subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", str(path)], stderr=subprocess.DEVNULL))
        except Exception:
            return {}


places = ["System/Library/CoreServices/SpringBoard.app", "System/Library/PrivateFrameworks/SpringBoardHome.framework", "System/Library/PrivateFrameworks/ChronoUIServices.framework",
          "System/Library/PrivateFrameworks/UIKitCore.framework", "System/Library/PreferenceBundles", "Applications", "System/Library/ExtensionKit/Extensions", "System/Library/PrivateFrameworks/ShareSheet.framework"]
found = {}
for place in places:
    for file in (root / place).rglob("*"):
        # Newer systems keep every language in one .loctable; older ones have a folder for each.
        if file.suffix == ".loctable":
            table = read(file)
            english, arabic = table.get("en", {}), table.get("ar", {})
        elif file.suffix == ".strings" and file.parent.name == "ar.lproj":
            arabic, english = read(file), read(file.parent.parent / "en.lproj" / file.name)
        else:
            continue
        for key, text in english.items():
            if isinstance(text, str) and text in WORDS and isinstance(arabic.get(key), str):
                found.setdefault(text, {}).setdefault(arabic[key], str(file.relative_to(root)))
for text in sorted(WORDS):
    print(text, "=>", found.get(text, "not found"))
