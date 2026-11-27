#!/usr/bin/env python3
"""Puts Windows paths into KIO's address bar. Stops if the source changed."""
import pathlib
import shutil
import sys

src = pathlib.Path(sys.argv[1]) / "src/filewidgets"
shutil.copy(sys.argv[2], src / "spiritpaths.h")
f = src / "kurlnavigator.cpp"
s = f.read_text(encoding="utf-8")


def sub(old, new, count=1):
    global s
    if s.count(old) != count:
        sys.exit(f"kurlnavigator.cpp: expected {count}x, found {s.count(old)}x: {old!r}")
    s = s.replace(old, new)


sub('#include "kurlnavigatortogglebutton_p.h"\n', '#include "kurlnavigatortogglebutton_p.h"\n#include "spiritpaths.h"\n')
# what the bar shows while it is being edited
SHOW = """    if (const auto win = SpiritPaths::toWindows({url}); win) {{
        m_pathBox->setEditText(*win);
    }}
"""
sub("    m_pathBox->setUrl(q->locationUrl());\n",
    "    m_pathBox->setUrl(q->locationUrl());\n" + SHOW.format(url="q->locationUrl()"))
sub("        m_pathBox->setUrl(currentUrl);\n",
    "        m_pathBox->setUrl(currentUrl);\n" + SHOW.format(url="currentUrl"))
# what can be typed into it
sub("    // Using the stat job below, check if the url and text match a local dir; but first\n",
    """    if (const auto winUrl = SpiritPaths::fromWindows(text); winUrl) {
        applyUrl(*winUrl);
        return;
    }

    // Using the stat job below, check if the url and text match a local dir; but first
""")
sub("    KUriFilterData filteredData(d->m_pathBox->currentText().trimmed());\n",
    """    if (const auto winUrl = SpiritPaths::fromWindows(d->m_pathBox->currentText()); winUrl) {
        return *winUrl;
    }
    KUriFilterData filteredData(d->m_pathBox->currentText().trimmed());
""")
# "Copy" and the folder list tooltip
sub("mimeData->setText(q->locationUrl().toDisplayString(QUrl::PreferLocalFile));",
    "mimeData->setText(SpiritPaths::toWindows(q->locationUrl()).value_or(q->locationUrl().toDisplayString(QUrl::PreferLocalFile)));")
# breadcrumbs outside of any place start at the disk, like Windows
sub("""            text = QStringLiteral("/");
#endif""", """            text = QStringLiteral("Z:");
#endif""")
f.write_text(s, encoding="utf-8")
print("address bar patched")
