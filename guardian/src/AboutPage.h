// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QUrl>

#include <cstdint>
#include <functional>

// What the Guardian tool's About page shows (ADR-0040): which version of
// Cairn Linux this computer runs, when its os-release says; which Fedora
// release that copy is derived from; where the licence texts are; and the
// two websites its buttons open, Cairn's and Fedora's. It reads those two
// places on this computer once, when it is made. It opens a web browser
// or a file manager only when a button is pressed, and looks nothing up,
// fetches nothing and checks for no browser before that. It puts the
// version on the clipboard only when its own button is pressed. Children
// never see the page: only a Guardian can run Family (ADR-0040).
class AboutPage : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The window is given one by main().")
    // Cairn's own version, from IMAGE_VERSION; empty when os-release is
    // not Cairn's or does not say. Never Fedora's number.
    Q_PROPERTY(QString version READ version CONSTANT)
    // The Fedora release Cairn's os-release names, such as "45"; empty
    // when the file is not Cairn's or has no plain number.
    Q_PROPERTY(QString fedoraRelease READ fedoraRelease CONSTANT)
    // The folder with the four licence texts; empty when one is missing.
    Q_PROPERTY(QString licenceFolder READ licenceFolder CONSTANT)
    // Written here, not in a translatable sentence, so no translation can
    // change the address Fedora's notice gives.
    Q_PROPERTY(QString fedoraAddress READ fedoraAddress CONSTANT)
    // The button whose last press opened nothing, by the opener's answer.
    Q_PROPERTY(Place notOpened READ notOpened NOTIFY notOpenedChanged)
    // What the last press on the button that copies the version came to,
    // by the clipboard's answer.
    Q_PROPERTY(VersionCopy versionCopy READ versionCopy NOTIFY versionCopyChanged)

public:
    enum class Place : std::uint8_t { None, CairnWebsite, FedoraWebsite, LicenceFolder };
    Q_ENUM(Place)
    enum class VersionCopy : std::uint8_t { NotAsked, Copied, NotCopied };
    Q_ENUM(VersionCopy)

    struct Setup {
        QString osRelease = QStringLiteral("/usr/lib/os-release");
        QString licenceFolder = QStringLiteral("/usr/share/licenses/cairn");
        // Asks the desktop to open an address, and gives the desktop's
        // answer. The real one's answer is Qt's, which under Wayland is
        // yes whatever happened. Empty here, so that nothing opens unless
        // main() gives the real one: a test that forgets it starts no
        // browser.
        std::function<bool(const QUrl&)> open;
        // Puts words on the desktop's clipboard, and answers whether the
        // clipboard then holds them. Empty here for the same reason: a
        // test that forgets it touches no clipboard.
        std::function<bool(const QString&)> copy;
    };

    explicit AboutPage(Setup setup, QObject* parent = nullptr);

    QString version() const;
    QString fedoraRelease() const;
    QString licenceFolder() const;
    // The address Cairn's button opens. No sentence on the page writes it
    // out: the button's own words name the site.
    // NOLINTNEXTLINE(readability-convert-member-functions-to-static)
    QString cairnAddress() const;
    // NOLINTNEXTLINE(readability-convert-member-functions-to-static)
    QString fedoraAddress() const;
    Place notOpened() const;
    VersionCopy versionCopy() const;

    // Opens Cairn's website, Fedora's website or the licence folder. The
    // address is this class's own: QML only names the place.
    Q_INVOKABLE void open(Place place);
    // Puts the version on the clipboard, as it is shown and nothing more,
    // so that it can be pasted into a message. Does nothing when
    // os-release names no version.
    Q_INVOKABLE void copyVersion();

signals:
    void notOpenedChanged();
    void versionCopyChanged();

private:
    Setup m_setup;
    QString m_version;
    QString m_fedoraRelease;
    QString m_licenceFolder;
    Place m_notOpened = Place::None;
    VersionCopy m_versionCopy = VersionCopy::NotAsked;
};
