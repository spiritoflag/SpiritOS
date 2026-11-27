// Windows paths for Spirit OS. C: is the Windows environment, the home folder is
// C:\Users\<name>, other disks have the letters spirit-drives gave them, and
// everything else is Z: - the same rules Windows programs see through Wine.
// SPDX-License-Identifier: LGPL-2.0-or-later
#pragma once
#include <QDir>
#include <QFileInfo>
#include <QString>
#include <QUrl>
#include <optional>

namespace SpiritPaths
{
inline QString home()
{
    return QDir::cleanPath(QDir::homePath());
}
inline QString prefix()
{
    return home() + QStringLiteral("/.local/share/winapps/default");
}
inline bool under(const QString &path, const QString &base)
{
    return path == base || path.startsWith(base + QLatin1Char('/'));
}
inline QString join(const QString &head, const QString &rest)
{
    QString r = rest;
    r.replace(QLatin1Char('/'), QLatin1Char('\\'));
    return r.isEmpty() ? (head.size() == 2 ? head + QLatin1Char('\\') : head) : head + r;
}

// /home is a link to /var/home: both spellings mean the same folder.
inline QString normal(const QString &path)
{
    QString p = QDir::cleanPath(path);
    if (p.startsWith(QLatin1String("/home/")) && home().startsWith(QLatin1String("/var/home/"))) {
        p.prepend(QLatin1String("/var"));
    }
    return p;
}

inline std::optional<QString> toWindows(const QUrl &url)
{
    if (!url.isLocalFile()) {
        return std::nullopt;
    }
    const QString p = normal(url.toLocalFile());
    const QString pc = home() + QStringLiteral("/This PC");
    if (p == pc) {
        return QStringLiteral("This PC");
    }
    if (p.startsWith(pc + QLatin1Char('/'))) { // This PC/Name (X:)/rest
        const QString tail = p.mid(pc.size() + 1);
        const QString disk = tail.section(QLatin1Char('/'), 0, 0);
        if (disk.size() > 4 && disk.endsWith(QLatin1String(":)"))) {
            return join(disk.mid(disk.size() - 3, 2).toUpper(), tail.mid(disk.size()));
        }
    }
    const QString c = prefix() + QStringLiteral("/drive_c");
    if (under(p, c)) {
        return join(QStringLiteral("C:"), p.mid(c.size()));
    }
    if (under(p, home())) {
        return QString(QStringLiteral("C:\\Users\\") + QFileInfo(home()).fileName() + join(QString(), p.mid(home().size())));
    }
    QString best;
    QChar letter;
    for (char l = 'd'; l <= 'y'; ++l) {
        const QFileInfo link(prefix() + QStringLiteral("/dosdevices/") + QLatin1Char(l) + QLatin1Char(':'));
        if (link.isSymLink()) {
            const QString target = QDir::cleanPath(link.symLinkTarget());
            if (target.size() > best.size() && target.size() > 1 && under(p, target)) {
                best = target;
                letter = QChar(QLatin1Char(l)).toUpper();
            }
        }
    }
    if (!best.isEmpty()) {
        return join(QString(letter) + QLatin1Char(':'), p.mid(best.size()));
    }
    return join(QStringLiteral("Z:"), p == QLatin1String("/") ? QString() : p);
}

// Windows ignores upper and lower case: find the real names.
inline QString resolve(const QString &base, const QString &rest)
{
    QString path = base;
    const auto parts = rest.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        QString next = path + QLatin1Char('/') + part;
        if (part != QLatin1String(".") && part != QLatin1String("..") && !QFileInfo::exists(next)) {
            const auto names = QDir(path).entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot);
            for (const QString &name : names) {
                if (name.compare(part, Qt::CaseInsensitive) == 0) {
                    next = path + QLatin1Char('/') + name;
                    break;
                }
            }
        }
        path = next;
    }
    return QDir::cleanPath(path);
}

inline std::optional<QUrl> fromWindows(const QString &input)
{
    QString t = input.trimmed();
    if (t.size() > 1 && t.startsWith(QLatin1Char('"')) && t.endsWith(QLatin1Char('"'))) {
        t = t.mid(1, t.size() - 2);
    }
    const QString user = QStringLiteral("C:\\Users\\") + QFileInfo(home()).fileName();
    const std::pair<QString, QString> vars[] = {
        {QStringLiteral("%USERPROFILE%"), user},
        {QStringLiteral("%APPDATA%"), user + QStringLiteral("\\AppData\\Roaming")},
        {QStringLiteral("%LOCALAPPDATA%"), user + QStringLiteral("\\AppData\\Local")},
        {QStringLiteral("%TEMP%"), user + QStringLiteral("\\AppData\\Local\\Temp")},
        {QStringLiteral("%PROGRAMFILES%"), QStringLiteral("C:\\Program Files")},
        {QStringLiteral("%WINDIR%"), QStringLiteral("C:\\Windows")},
        {QStringLiteral("%SYSTEMROOT%"), QStringLiteral("C:\\Windows")},
        {QStringLiteral("%SYSTEMDRIVE%"), QStringLiteral("C:")},
    };
    for (const auto &[name, value] : vars) {
        if (t.startsWith(name, Qt::CaseInsensitive)) {
            t = value + t.mid(name.size());
        }
    }
    if (t.compare(QLatin1String("This PC"), Qt::CaseInsensitive) == 0) {
        return QUrl::fromLocalFile(home() + QStringLiteral("/This PC"));
    }
    if (t.size() < 2 || t.at(1) != QLatin1Char(':') || !t.at(0).isLetter() || t.at(0).unicode() > 127) {
        return std::nullopt;
    }
    if (t.size() > 2 && t.at(2) != QLatin1Char('\\') && t.at(2) != QLatin1Char('/')) {
        return std::nullopt;
    }
    const QChar letter = t.at(0).toLower();
    QString rest = t.mid(2);
    rest.replace(QLatin1Char('\\'), QLatin1Char('/'));
    if (letter == QLatin1Char('z')) {
        return QUrl::fromLocalFile(resolve(QString(), rest).isEmpty() ? QStringLiteral("/") : QDir::cleanPath(QLatin1Char('/') + resolve(QString(), rest)));
    }
    if (letter == QLatin1Char('c')) {
        const QStringList parts = rest.split(QLatin1Char('/'), Qt::SkipEmptyParts);
        if (parts.size() >= 2 && parts.at(0).compare(QLatin1String("users"), Qt::CaseInsensitive) == 0
            && parts.at(1).compare(QFileInfo(home()).fileName(), Qt::CaseInsensitive) == 0) {
            // Documents, Downloads, ... are the home folder's; AppData is Wine's.
            const QString tail = parts.mid(2).join(QLatin1Char('/'));
            const QString inHome = resolve(home(), tail);
            if (tail.isEmpty() || QFileInfo::exists(inHome)) {
                return QUrl::fromLocalFile(inHome);
            }
        }
        return QUrl::fromLocalFile(resolve(prefix() + QStringLiteral("/drive_c"), rest));
    }
    const QFileInfo link(prefix() + QStringLiteral("/dosdevices/") + letter + QLatin1Char(':'));
    if (!link.isSymLink()) {
        return std::nullopt;
    }
    return QUrl::fromLocalFile(resolve(QDir::cleanPath(link.symLinkTarget()), rest));
}
} // namespace SpiritPaths
