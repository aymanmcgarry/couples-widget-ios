#!/usr/bin/env python3
"""Breaks one line of Core/ at a time and runs the tests. A break nobody notices is a test that is missing.

    python3 scripts/break_lines.py [PART/OF [Core/File.swift ...]]     such as 1/3 to share the work between copies of the repo

IN can hold a place to run them, such as "docker exec box". Prints every break that no test noticed. ACCEPTED holds the ones that were looked at and change nothing a person could see.
"""
import glob, os, re, subprocess, sys

SWAPS = [(" == ", " != "), (" != ", " == "), (" && ", " || "), (" || ", " && "), (" < ", " >= "), (" > ", " <= "), (" <= ", " > "), (" >= ", " < "),
         ("true", "false"), ("false", "true"), (" + ", " - "), (" - ", " + "), ("max(", "min("), ("min(", "max("), (".host", ".guest"), (".guest", ".host"),
         (".together", ".ended"), (".ended", ".together"), (".inviting", ".ended"), ("!$0", "$0"), ("!photo", "photo"), ("!couple", "couple"), (".first", ".last")]
SLOW = "testAnyOrderEndsTheSame"
SKIP = {"Core/Local.swift", "Core/Cloud.swift"}
ACCEPTED = set(line.rstrip("\n") for line in open("scripts/accepted_breaks.txt", encoding="utf-8")) if glob.glob("scripts/accepted_breaks.txt") else set()


def breaks(path):
    lines = open(path, encoding="utf-8").read().split("\n")
    for number, line in enumerate(lines):
        code = line.split("//")[0]
        if not code.strip() or re.match(r"\s*(import|struct|enum|protocol|extension|case \w+(, \w+)*$|case \w+\(|@)", code): continue
        seen = {line}
        for old, new in SWAPS:
            for hit in re.finditer(re.escape(old), code):
                if old == ".first" and "{ $0.id == " in code: continue  # Ids are there once.
                if old[0].isalpha() and (code[hit.start() - 1:hit.start()].isalnum() or code[hit.start() - 1:hit.start()] == "."): continue
                seen.add(line[:hit.start()] + new + line[hit.end():])
        # A step that is left out.
        if re.match(r"\s*(try (await )?|await |_ = )?[\w$.?!\[\]]+(\([^{]*\)| [-+]?= [^{]*)$", code) and not re.match(r"\s*(let|var|return|func|case|static)\b", code):
            seen.add(re.match(r"\s*", line).group() + "_ = 0")
        for number_at in re.finditer(r"(?<![\w.\"%$])(\d+)(?![\w.\"])", code):
            seen.add(line[:number_at.start()] + str(int(number_at.group()) + 1) + line[number_at.end():])
        for broken in sorted(seen - {line}):
            yield number, line, broken


def noticed():
    """True if a test fails or hangs, or the code no longer compiles. The slow test runs only when the others see nothing."""
    command = ["timeout", "-k", "5", "90", "swift", "test", "--quiet"]
    return any(subprocess.run(os.environ.get("IN", "").split() + command + [which, SLOW], capture_output=True).returncode for which in ("--skip", "--filter"))


part, of = map(int, (sys.argv[1] if len(sys.argv) > 1 else "1/1").split("/"))
files = sys.argv[2:] or [path for path in sorted(glob.glob("Core/*.swift")) if path not in SKIP]
work = [(path, *one) for path in files for one in breaks(path)][part - 1::of]
print(len(work), "breaks", flush=True)
missed = 0
for done, (path, number, line, broken) in enumerate(work):
    if done % 50 == 0: print(f"... {done}", flush=True)
    if f"{path}: {line.strip()} >> {broken.strip()}" in ACCEPTED: continue
    original = open(path, encoding="utf-8").read()
    lines = original.split("\n")
    lines[number] = broken
    try:
        open(path, "w", encoding="utf-8").write("\n".join(lines))
        if not noticed():
            missed += 1
            print(f"{path}:{number + 1}\n  was {line.strip()}\n  now {broken.strip()}", flush=True)
    finally:
        open(path, "w", encoding="utf-8").write(original)
print("Not noticed:", missed)
sys.exit(1 if missed else 0)
