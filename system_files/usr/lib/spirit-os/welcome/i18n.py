"""Welcome in the language of the account. The English text is the key; each
language module (wl_de.py ...) gives the same texts in its language, in the
order of texts.STRINGS. %1 stands for a value."""
import importlib
import os

from texts import STRINGS  # noqa: F401  (also used by the tests)

CODES = ["ro", "de", "fr", "es", "it", "pt", "pt_BR", "nl", "pl", "cs", "hu", "sv", "da", "fi", "nb", "tr", "el", "uk", "bg"]
TR = {code: importlib.import_module(f"wl_{code}").T for code in CODES}


def locale():
    """The language the account uses, like de_DE."""
    for var in ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        value = os.environ.get(var, "").split(":")[0].split(".")[0]
        if value and value not in ("C", "POSIX"):
            return value
    return "en_US"


def table(code=None):
    code = code or locale()
    return {**TR.get(code[:2], {}), **TR.get(code, {})}
