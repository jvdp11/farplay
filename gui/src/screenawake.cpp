// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include "screenawake.h"

#include <QGuiApplication>
#include <QLoggingCategory>
#include <QTimer>

#ifdef CHIAKI_HAVE_DBUS
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusUnixFileDescriptor>
#include <fcntl.h>
#include <unistd.h>
#endif

#ifdef CHIAKI_HAVE_WAYLAND_IDLE_INHIBIT
#include <qpa/qplatformnativeinterface.h>
#include <wayland-client.h>
#include <cstring>
#include "idle-inhibit-unstable-v1-client-protocol.h"
#endif

#ifdef Q_OS_WIN
#include <windows.h>
#endif

#ifdef Q_OS_MACOS
#include <IOKit/pwr_mgt/IOPMLib.h>
#endif

Q_LOGGING_CATEGORY(screenAwake, "chiaki.awake", QtInfoMsg)

ScreenAwake::ScreenAwake(QObject *parent) : QObject(parent) {}

ScreenAwake::~ScreenAwake()
{
    release();
#ifdef CHIAKI_HAVE_WAYLAND_IDLE_INHIBIT
    if (wl_manager)
        zwp_idle_inhibit_manager_v1_destroy(static_cast<zwp_idle_inhibit_manager_v1 *>(wl_manager));
    if (wl_queue)
        wl_event_queue_destroy(static_cast<wl_event_queue *>(wl_queue));
#endif
}

void ScreenAwake::hold(QWindow *w)
{
    if (is_held)
        return;
    is_held = true;
    generation++;
    window = w;

    holdWayland();
    holdDBus();
    // A window that is hidden and shown again gets a new surface, and the
    // inhibitor belongs to the surface.
    if (window)
        visible_connection = connect(window, &QWindow::visibleChanged, this, [this](bool visible) {
            if (!is_held)
                return;
            releaseWayland();
            // The window says it is visible before its new surface exists, so ask again shortly.
            if (visible)
                QTimer::singleShot(250, this, [this] {
                    if (is_held)
                        holdWayland();
                });
        });

#ifdef Q_OS_WIN
    // Asked for and given back on this same thread, as the call requires.
    SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED | ES_SYSTEM_REQUIRED);
#endif
#ifdef Q_OS_MACOS
    IOPMAssertionID id = 0;
    if (IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionLevelOn,
                                    CFSTR("Remote Play session"), &id) == kIOReturnSuccess)
        mac_assertion = id;
#endif
}

void ScreenAwake::release()
{
    if (!is_held)
        return;
    is_held = false;
    generation++;
    disconnect(visible_connection);

    releaseWayland();
    releaseDBus();
#ifdef Q_OS_WIN
    SetThreadExecutionState(ES_CONTINUOUS);
#endif
#ifdef Q_OS_MACOS
    if (mac_assertion) {
        IOPMAssertionRelease(mac_assertion);
        mac_assertion = 0;
    }
#endif
}

#ifdef CHIAKI_HAVE_WAYLAND_IDLE_INHIBIT

namespace {

struct RegistryFind
{
    wl_registry *registry = nullptr;
    zwp_idle_inhibit_manager_v1 *manager = nullptr;
};

void registryGlobal(void *data, wl_registry *registry, uint32_t name, const char *interface, uint32_t)
{
    auto *find = static_cast<RegistryFind *>(data);
    if (!find->manager && std::strcmp(interface, zwp_idle_inhibit_manager_v1_interface.name) == 0)
        find->manager = static_cast<zwp_idle_inhibit_manager_v1 *>(
            wl_registry_bind(registry, name, &zwp_idle_inhibit_manager_v1_interface, 1));
}

void registryGlobalRemove(void *, wl_registry *, uint32_t) {}

const wl_registry_listener registry_listener = { registryGlobal, registryGlobalRemove };

} // namespace

void ScreenAwake::holdWayland()
{
    if (wl_inhibitor || !window || !QGuiApplication::platformName().startsWith(QLatin1String("wayland")))
        return;
    QPlatformNativeInterface *native = QGuiApplication::platformNativeInterface();
    if (!native)
        return;
    auto *display = static_cast<wl_display *>(native->nativeResourceForIntegration("wl_display"));
    auto *surface = static_cast<wl_surface *>(native->nativeResourceForWindow("surface", window));
    if (!display || !surface)
        return;

    if (!wl_manager && !wl_probed) {
        wl_probed = true;
        // Qt reads the display's own queue from its event thread, so the
        // registry is asked on a queue of ours and the answer waited for there.
        wl_event_queue *queue = wl_display_create_queue(display);
        auto *wrapped = static_cast<wl_display *>(wl_proxy_create_wrapper(display));
        wl_proxy_set_queue(reinterpret_cast<wl_proxy *>(wrapped), queue);
        RegistryFind find;
        find.registry = wl_display_get_registry(wrapped);
        wl_proxy_wrapper_destroy(wrapped);
        wl_registry_add_listener(find.registry, &registry_listener, &find);
        wl_display_roundtrip_queue(display, queue);
        wl_registry_destroy(find.registry);
        wl_queue = queue;
        wl_manager = find.manager;
        if (!wl_manager) {
            qCInfo(screenAwake) << "The compositor has no idle-inhibit protocol; relying on D-Bus";
            return;
        }
    }
    if (!wl_manager)
        return;

    wl_inhibitor = zwp_idle_inhibit_manager_v1_create_inhibitor(static_cast<zwp_idle_inhibit_manager_v1 *>(wl_manager), surface);
    wl_display_flush(display);
    if (wl_inhibitor)
        qCInfo(screenAwake) << "Holding a Wayland idle inhibitor on the stream window";
}

void ScreenAwake::releaseWayland()
{
    if (!wl_inhibitor)
        return;
    zwp_idle_inhibitor_v1_destroy(static_cast<zwp_idle_inhibitor_v1 *>(wl_inhibitor));
    wl_inhibitor = nullptr;
    if (QPlatformNativeInterface *native = QGuiApplication::platformNativeInterface())
        if (auto *display = static_cast<wl_display *>(native->nativeResourceForIntegration("wl_display")))
            wl_display_flush(display);
}

#else

void ScreenAwake::holdWayland() {}
void ScreenAwake::releaseWayland() {}

#endif

#ifdef CHIAKI_HAVE_DBUS

void ScreenAwake::holdDBus()
{
    const QString app = QGuiApplication::applicationDisplayName();
    const QString reason = tr("Remote Play session");
    const quint64 asked = generation;

    // Desktops that answer org.freedesktop.ScreenSaver (KDE, Xfce, Cinnamon, idle daemons).
    {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"),
                                                           QStringLiteral("/ScreenSaver"),
                                                           QStringLiteral("org.freedesktop.ScreenSaver"),
                                                           QStringLiteral("Inhibit"));
        call << app << reason;
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, asked] {
            watcher->deleteLater();
            const QDBusPendingReply<quint32> reply = *watcher;
            if (reply.isError())
                return;
            screensaver_cookie = reply.value();
            has_screensaver_cookie = true;
            // Released while the answer was on its way: give it straight back.
            if (asked != generation)
                releaseDBus();
        });
    }

    // GNOME, which has neither the Wayland protocol nor always the name above. 8 is "idle".
    {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.gnome.SessionManager"),
                                                           QStringLiteral("/org/gnome/SessionManager"),
                                                           QStringLiteral("org.gnome.SessionManager"),
                                                           QStringLiteral("Inhibit"));
        call << QGuiApplication::desktopFileName() << quint32(0) << reason << quint32(8);
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, asked] {
            watcher->deleteLater();
            const QDBusPendingReply<quint32> reply = *watcher;
            if (reply.isError())
                return;
            gnome_cookie = reply.value();
            has_gnome_cookie = true;
            if (asked != generation)
                releaseDBus();
        });
    }

    // logind, which idle daemons such as hypridle and swayidle can be set to honour.
    {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.login1"),
                                                           QStringLiteral("/org/freedesktop/login1"),
                                                           QStringLiteral("org.freedesktop.login1.Manager"),
                                                           QStringLiteral("Inhibit"));
        call << QStringLiteral("idle") << app << reason << QStringLiteral("block");
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, asked] {
            watcher->deleteLater();
            const QDBusPendingReply<QDBusUnixFileDescriptor> reply = *watcher;
            if (reply.isError())
                return;
            const int received = reply.value().fileDescriptor();
            if (received == -1)
                return;
            if (logind_fd >= 0)
                close(logind_fd);
            logind_fd = fcntl(received, F_DUPFD_CLOEXEC, 3);
            if (asked != generation)
                releaseDBus();
        });
    }
}

void ScreenAwake::releaseDBus()
{
    if (has_screensaver_cookie) {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"),
                                                           QStringLiteral("/ScreenSaver"),
                                                           QStringLiteral("org.freedesktop.ScreenSaver"),
                                                           QStringLiteral("UnInhibit"));
        call << screensaver_cookie;
        QDBusConnection::sessionBus().asyncCall(call);
        has_screensaver_cookie = false;
    }
    if (has_gnome_cookie) {
        QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.gnome.SessionManager"),
                                                           QStringLiteral("/org/gnome/SessionManager"),
                                                           QStringLiteral("org.gnome.SessionManager"),
                                                           QStringLiteral("Uninhibit"));
        call << gnome_cookie;
        QDBusConnection::sessionBus().asyncCall(call);
        has_gnome_cookie = false;
    }
    if (logind_fd >= 0) {
        close(logind_fd);
        logind_fd = -1;
    }
}

#else

void ScreenAwake::holdDBus() {}
void ScreenAwake::releaseDBus() {}

#endif
