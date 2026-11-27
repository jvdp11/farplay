// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#pragma once

#include <QObject>
#include <QPointer>
#include <QWindow>

// Keeps the screen on for as long as a stream is showing: no screensaver, no
// dimming, no lock, whether or not the controller is being touched. Every
// system has its own way of being asked, and on Linux there are several, so
// each one that is present is used:
//   Wayland   the idle-inhibit protocol on the stream's window
//   D-Bus     org.freedesktop.ScreenSaver, org.gnome.SessionManager, and a
//             logind idle inhibitor
//   Windows   SetThreadExecutionState
//   macOS     an IOKit power assertion
class ScreenAwake : public QObject
{
    Q_OBJECT

public:
    explicit ScreenAwake(QObject *parent = nullptr);
    ~ScreenAwake() override;

    void hold(QWindow *window);
    void release();
    bool held() const { return is_held; }

private:
    void holdWayland();
    void releaseWayland();
    void holdDBus();
    void releaseDBus();

    bool is_held = false;
    quint64 generation = 0;
    QPointer<QWindow> window;
    QMetaObject::Connection visible_connection;

    // Wayland
    void *wl_manager = nullptr;
    void *wl_inhibitor = nullptr;
    void *wl_queue = nullptr;
    bool wl_probed = false;

    // D-Bus
    bool has_screensaver_cookie = false;
    quint32 screensaver_cookie = 0;
    bool has_gnome_cookie = false;
    quint32 gnome_cookie = 0;
    int logind_fd = -1;

    // macOS
    quint32 mac_assertion = 0;
};
