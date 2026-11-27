#include "systemdinhibit.h"

#ifdef CHIAKI_HAVE_DBUS
#include <fcntl.h>
#include <unistd.h>
#include <QDBusMessage>
#include <QDBusConnection>
#include <QDBusPendingReply>
#include <QDBusPendingCallWatcher>
#include <QDBusUnixFileDescriptor>
#endif

SystemdInhibit::SystemdInhibit(const QString &who, const QString &why, const QString &what, const QString &mode, QObject *parent)
    : QObject(parent)
    , who(who)
    , why(why)
    , what(what)
    , mode(mode)
{
#ifdef CHIAKI_HAVE_DBUS
    QDBusConnection::systemBus().connect(QStringLiteral("org.freedesktop.login1"),
                                         QStringLiteral("/org/freedesktop/login1"),
                                         QStringLiteral("org.freedesktop.login1.Manager"),
                                         QStringLiteral("PrepareForSleep"),
                                         this,
                                         SIGNAL(login1PrepareForSleep(bool)));
    idle_release.setSingleShot(true);
    idle_release.setInterval(60 * 1000);
    connect(&idle_release, &QTimer::timeout, this, [this] {
        if (idle_fd >= 0)
            close(idle_fd);
        idle_fd = -1;
    });
#endif
}

// An inhibitor lasts as long as its descriptor is open, so one left open
// would keep the machine awake until the app exits.
SystemdInhibit::~SystemdInhibit()
{
#ifdef CHIAKI_HAVE_DBUS
    if (fd >= 0)
        close(fd);
    if (idle_fd >= 0)
        close(idle_fd);
#endif
}

void SystemdInhibit::inhibit()
{
#ifdef CHIAKI_HAVE_DBUS
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.login1"),
                                                       QStringLiteral("/org/freedesktop/login1"),
                                                       QStringLiteral("org.freedesktop.login1.Manager"),
                                                       QStringLiteral("Inhibit"));
    call << what << who << why << mode;

    QDBusPendingCallWatcher *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        const QDBusPendingReply<QDBusUnixFileDescriptor> reply = *watcher;
        if (reply.isError()) {
            qWarning() << "Inhibit Error:" << reply.error().name() << reply.error().message();
        } else {
            const int received = reply.value().fileDescriptor();
            if (received == -1) {
                qWarning() << "Received invalid fd";
            } else {
                // A second request replaces the first rather than leaking it
                if (fd >= 0)
                    close(fd);
                fd = fcntl(received, F_DUPFD_CLOEXEC, 3);
            }
        }
    });
#endif
}

void SystemdInhibit::holdIdleInhibitor()
{
#ifdef CHIAKI_HAVE_DBUS
    idle_release.start();
    if (idle_fd >= 0 || idle_pending)
        return;
    idle_pending = true;
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.login1"),
                                                       QStringLiteral("/org/freedesktop/login1"),
                                                       QStringLiteral("org.freedesktop.login1.Manager"),
                                                       QStringLiteral("Inhibit"));
    call << QStringLiteral("idle") << who << QStringLiteral("Controller in use") << QStringLiteral("block");
    QDBusPendingCallWatcher *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        idle_pending = false;
        const QDBusPendingReply<QDBusUnixFileDescriptor> reply = *watcher;
        if (reply.isError()) {
            qWarning() << "Idle Inhibit Error:" << reply.error().name() << reply.error().message();
            return;
        }
        const int received = reply.value().fileDescriptor();
        if (received != -1)
            idle_fd = fcntl(received, F_DUPFD_CLOEXEC, 3);
    });
#endif
}

void SystemdInhibit::simulateUserActivity()
{
#ifdef CHIAKI_HAVE_DBUS
    if (screensaver_missing) {
        holdIdleInhibitor();
        return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"),
                                                       QStringLiteral("/ScreenSaver"),
                                                       QStringLiteral("org.freedesktop.ScreenSaver"),
                                                       QStringLiteral("SimulateUserActivity"));
    call;

    QDBusPendingCallWatcher *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher]() {
        watcher->deleteLater();
        const QDBusPendingReply<void> reply = *watcher;
        if (reply.isError() && !screensaver_missing) {
            // Said once; from here on the idle inhibitor does the job.
            qInfo() << "No screensaver service to notify (" << reply.error().name() << "); holding a logind idle inhibitor while the controller is in use";
            screensaver_missing = true;
            holdIdleInhibitor();
        }
    });
#endif
}

void SystemdInhibit::login1PrepareForSleep(bool start)
{
    if (start)
        emit sleep();
    else
        emit resume();
}

void SystemdInhibit::release()
{
#ifdef CHIAKI_HAVE_DBUS
    if (fd >= 0)
        close(fd);
    fd = -1;
#endif
}
