#!/usr/bin/python3
"""Every Setup and Welcome language has every text, and no unknown ones.

    python3 test/check-translations.py SETUP_DIR WELCOME_DIR
"""
import sys

setup_dir, welcome_dir = sys.argv[1], sys.argv[2]
sys.path[:0] = [setup_dir, welcome_dir]
from strings import LANGUAGES, TEXT  # noqa: E402
from i18n import STRINGS, TR  # noqa: E402

bad = []
# Same in every language (file system names, "USB").
same = {"fsExt4", "fsBtrfs", "usb"}
english = set(TEXT["en"])
for code, _, _ in LANGUAGES:
    lang = code[:2]
    if lang == "en":
        continue
    have = set(TEXT.get(lang, {})) | set(TEXT.get(code, {}))
    if missing := english - same - have:
        bad.append(f"setup {code}: missing {sorted(missing)}")
for key, texts in TEXT.items():
    if extra := set(texts) - english:
        bad.append(f"setup {key}: unknown {sorted(extra)}")
    for k, v in texts.items():
        # Placeholder-free texts only; "Spirit OS" must stay as is.
        if "Spirit OS" in TEXT["en"].get(k, "") and "Spirit OS" not in v:
            bad.append(f"setup {key}.{k}: lost the name Spirit OS")

strings = set(STRINGS)
for code, _, _ in LANGUAGES:
    if code.startswith("en"):
        continue
    t = {**TR.get(code[:2], {}), **TR.get(code, {})}
    for k, v in t.items():
        if k.count("%1") != v.count("%1"):
            bad.append(f"welcome {code}: %1 lost in {k!r}")
    if missing := strings - set(t):
        bad.append(f"welcome {code}: missing {len(missing)}: {sorted(missing)[:5]}")
for key, t in TR.items():
    if extra := set(t) - strings:
        bad.append(f"welcome {key}: unknown {sorted(extra)[:5]}")

print("\n".join(bad) or f"translations OK: {len(LANGUAGES)} languages")
sys.exit(1 if bad else 0)
