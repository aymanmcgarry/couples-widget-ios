#!/usr/bin/env python3
"""Checks that every text in the app has a finished translation. Run it after changing any text.

    python3 scripts/translations.py          fails if a text is missing, left over, or has the wrong blanks
    python3 scripts/translations.py keys     lists every text the app shows
    python3 scripts/translations.py release  fails while a text in a language of the next update still waits for a fluent
                                             reader, then takes the other languages out of the files (don't commit that)
    python3 scripts/translations.py sort     after moving a month out of Later/, moves its translations along

The texts of the months in Later/ have a catalog of their own, so the app never contains what isn't out yet.
"""
import glob, json, re, sys

APP = ("Translations/Localizable.xcstrings", ["App", "Core", "Core/Months", "Shared", "Shared/Frames", "Widget"])
LATER = ("Later/Localizable.xcstrings", ["Later/Core"])
LANGUAGES = ["es-MX", "pt-BR", "ja", "de", "fr", "es", "it", "ko", "zh-Hant", "ar"]
# Arabic has six forms for counted things.
PLURALS = ["zero", "one", "two", "few", "many", "other"]
# What the next update brings. The rest follow in the one after it: add them here then.
NEXT_UPDATE = ["es-MX", "pt-BR", "ja", "de"]
# The number in these never changes, so one form is enough.
FIXED = {"Every photo open, not just the last %lld"}
# Not shown to people, or the same in every language.
SKIP = {"America/Chicago", "Europe/Copenhagen", "Maya", "LLLL", "LLLL y", "MMMd", "yMMMd", "yyyy-MM-dd HH.mm", "EEE", "No link", "No image", "%@", "%lld", "%@ %@", "Sill",
        # iCloud record names and fonts.
        "ArrivalForGuest", "Heart", "Together", "ArrivalForHost", "Barred", "Blocked", "Person", "Removed", "Report", "InstrumentSans-Medium", "InstrumentSans-SemiBold", "IBMPlexSansArabic-Medium", "IBMPlexSansArabic-SemiBold"}


def literals(code):
    """Every text in quotes, with \\( ) blanks turned into the ones Swift uses: %lld for whole numbers, %@ for the rest."""
    found, at = [], 0
    while at < len(code):
        if code.startswith("//", at):
            at = code.find("\n", at) % (len(code) + 1)
        elif code.startswith("/*", at):
            at = code.find("*/", at) + 2
        elif code[at] == '"':
            text, at = literal(code, at, found)
            found.append(text)
        else:
            at += 1
    return found


def literal(code, at, found):
    fence = '"""' if code.startswith('"""', at) else '"'
    at += len(fence)
    out = ""
    while not code.startswith(fence, at):
        if code[at] != "\\":
            out += code[at]; at += 1
        elif code[at + 1] == "(":
            start, depth, at = at + 2, 1, at + 2
            while depth:
                if code[at] == '"':
                    inner, at = literal(code, at, found)
                    found.append(inner)
                    continue
                depth += {"(": 1, ")": -1}.get(code[at], 0)
                at += 1
            blank = code[start:at - 1]
            out += "%lld" if re.fullmatch(r"(\w+\.)*(count|waiting|freePhotos|words)", blank) and blank != "photo.words" else "%@"
        else:
            out += {"n": "\n", '"': '"', "\\": "\\"}.get(code[at + 1], "")
            at += 2
    if fence == '"""':
        lines = out.split("\n")
        indent = len(lines[-1])
        out = "\n".join(line[indent:] for line in lines[1:-1])
    return out, at + len(fence)


def keys(folders):
    texts = set()
    for path in sorted(path for folder in folders for path in glob.glob(folder + "/*.swift")):
        for text in literals(open(path, encoding="utf-8").read()):
            is_words = " " in text or re.match(r"[A-Z][a-z]", text) or text == "OK"
            if is_words and re.search("[A-Za-z]{2}", re.sub(r"%\w+|%@", "", text)) and text not in SKIP and not text.startswith(("http", "[", "sms:")):
                texts.add(text)
            elif text == "%@, %@":
                texts.add(text)
    return texts


def blanks(text):
    return sorted(re.sub(r"\d+\$", "", blank) for blank in re.findall(r"%(?:\d+\$)?(?:lld|@)", text))


def read(path):
    return json.load(open(path, encoding="utf-8"))["strings"]


def write(path, texts):
    with open(path, "w", encoding="utf-8") as file:
        json.dump({"sourceLanguage": "en", "strings": texts, "version": "1.0"}, file, ensure_ascii=False, indent=2)
        file.write("\n")


def sort():
    texts = {**read(APP[0]), **read(LATER[0])}
    for path, folders in (APP, LATER):
        write(path, {key: texts[key] for key in sorted(keys(folders) & texts.keys())})


def keep_only(languages):
    for path in (APP[0], "Translations/InfoPlist.xcstrings"):
        texts = read(path)
        for text in texts.values():
            text["localizations"] = {language: words for language, words in text.get("localizations", {}).items() if language in ["en", *languages]}
        write(path, texts)


def problems(path, folders, release):
    catalog, wanted = read(path), keys(folders)
    for key in sorted(wanted - catalog.keys()):
        yield f"not translated: {key!r}"
    for key in sorted(catalog.keys() - wanted):
        yield f"no longer in the app: {key!r}"
    for key in sorted(wanted & catalog.keys()):
        for language in LANGUAGES:
            entry = catalog[key].get("localizations", {}).get(language, {})
            forms = entry.get("variations", {}).get("plural", {})
            unit = entry.get("stringUnit") or forms.get("other", {}).get("stringUnit")
            if not unit or not unit["value"].strip():
                yield f"{language} is missing: {key!r}"
            elif language == "ar" and ("%lld" in key) != (sorted(forms) == sorted(PLURALS)) and key not in FIXED:
                yield f"{language} needs all six plural forms: {key!r}"
            elif blanks(unit["value"]) != blanks(key) or len(blanks(key)) > 1 and "%@" in unit["value"]:
                yield f"{language} has the wrong blanks: {key!r}"
            elif release and language in NEXT_UPDATE and unit["state"] != "translated":
                yield f"{language} waits for a fluent reader: {key!r}"


if __name__ == "__main__":
    if sys.argv[1:] == ["keys"]:
        print(json.dumps(sorted(keys(APP[1])), ensure_ascii=False, indent=0))
    else:
        if sys.argv[1:] == ["sort"]:
            sort()
        found = list(problems(*APP, sys.argv[1:] == ["release"])) + list(problems(*LATER, False))
        print("\n".join(found) or "Every text is translated.")
        if sys.argv[1:] == ["release"] and not found:
            keep_only(NEXT_UPDATE)
        sys.exit(bool(found))
