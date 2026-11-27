// Run by compile.sh: the build stops if a path rule breaks.
#include "spiritpaths.h"
#include <QFile>
#include <QTemporaryDir>
#include <cstdio>
#include <cstdlib>

static int bad = 0;
static void eq(const QString &got, const QString &want, const char *what)
{
    if (got != want) {
        ++bad;
        std::fprintf(stderr, "FAIL %s: got '%s', expected '%s'\n", what, qPrintable(got), qPrintable(want));
    }
}

int main()
{
    QTemporaryDir tmp;
    const QString h = tmp.path() + QStringLiteral("/ana");
    const QString p = h + QStringLiteral("/.local/share/winapps/default");
    const QString disk = tmp.path() + QStringLiteral("/mnt/games");
    QDir().mkpath(h + QStringLiteral("/Documents/Work"));
    QDir().mkpath(h + QStringLiteral("/This PC"));
    QDir().mkpath(p + QStringLiteral("/drive_c/Program Files/App"));
    QDir().mkpath(p + QStringLiteral("/drive_c/users/ana/AppData/Roaming"));
    QDir().mkpath(p + QStringLiteral("/dosdevices"));
    QDir().mkpath(disk + QStringLiteral("/Steam"));
    QFile::link(disk, p + QStringLiteral("/dosdevices/d:"));
    qputenv("HOME", h.toLocal8Bit());
    auto w = [](const QString &path) { return SpiritPaths::toWindows(QUrl::fromLocalFile(path)).value_or(QStringLiteral("-")); };
    auto l = [](const char *text) {
        const auto u = SpiritPaths::fromWindows(QString::fromLatin1(text));
        return u ? u->toLocalFile() : QStringLiteral("-");
    };
    eq(w(h), QStringLiteral("C:\\Users\\ana"), "home");
    eq(w(h + QStringLiteral("/Documents/Work")), QStringLiteral("C:\\Users\\ana\\Documents\\Work"), "documents");
    eq(w(p + QStringLiteral("/drive_c")), QStringLiteral("C:\\"), "C root");
    eq(w(p + QStringLiteral("/drive_c/Program Files/App")), QStringLiteral("C:\\Program Files\\App"), "program files");
    eq(w(h + QStringLiteral("/This PC")), QStringLiteral("This PC"), "this pc");
    eq(w(h + QStringLiteral("/This PC/Local Disk (C:)/Windows")), QStringLiteral("C:\\Windows"), "through this pc");
    eq(w(disk), QStringLiteral("D:\\"), "D root");
    eq(w(disk + QStringLiteral("/Steam")), QStringLiteral("D:\\Steam"), "D folder");
    eq(w(disk + QStringLiteral("2")), QStringLiteral("Z:") + QString(disk).replace(QLatin1Char('/'), QLatin1Char('\\')) + QStringLiteral("2"), "similar name is not D");
    eq(w(QStringLiteral("/")), QStringLiteral("Z:\\"), "root");
    eq(SpiritPaths::toWindows(QUrl(QStringLiteral("trash:/"))).value_or(QStringLiteral("-")), QStringLiteral("-"), "trash");
    eq(l("C:\\"), p + QStringLiteral("/drive_c"), "from C root");
    eq(l("C:"), p + QStringLiteral("/drive_c"), "from C");
    eq(l("c:\\program files\\APP"), p + QStringLiteral("/drive_c/Program Files/App"), "case");
    eq(l("\"C:\\Program Files\""), p + QStringLiteral("/drive_c/Program Files"), "quotes");
    eq(l("C:\\Users\\ana\\documents"), h + QStringLiteral("/Documents"), "from documents");
    eq(l("C:/Users/ana"), h, "from home");
    eq(l("%APPDATA%"), p + QStringLiteral("/drive_c/users/ana/AppData/Roaming"), "appdata");
    eq(l("D:\\steam"), disk + QStringLiteral("/Steam"), "from D");
    eq(l("e:\\x"), QStringLiteral("-"), "unknown letter");
    eq(l("Z:\\usr"), QStringLiteral("/usr"), "from Z");
    eq(l("z:\\"), QStringLiteral("/"), "from Z root");
    eq(l("/usr/bin"), QStringLiteral("-"), "linux path");
    eq(l("sftp://host/x"), QStringLiteral("-"), "url");
    eq(l("notes"), QStringLiteral("-"), "name");
    if (bad == 0) {
        std::puts("spiritpaths: all checks passed");
    }
    return bad ? 1 : 0;
}
