"""Setup in the languages other than English and Romanian: one module per
language (tr_de.py ...), each holding T; tr_pt_BR.py only what differs."""
import importlib

CODES = ["de", "fr", "es", "it", "pt", "pt_BR", "nl", "pl", "cs", "hu", "sv", "da", "fi", "nb", "tr", "el", "uk", "bg"]

MORE = {code: importlib.import_module(f"tr_{code}").T for code in CODES}
