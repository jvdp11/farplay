#pragma once

#include <QObject>
#include <QTimer>

class SystemdInhibit : public QObject
{
    Q_OBJECT

public:
    SystemdInhibit(const QString &who, const QString &why, const QString &what, const QString &mode, QObject *parent = nullptr);
    ~SystemdInhibit() override;

    void inhibit();
    void simulateUserActivity();
    void release();

signals:
    void sleep();
    void resume();

private slots:
    void login1PrepareForSleep(bool start);

private:
    QString who;
    QString why;
    QString what;
    QString mode;
    int fd = -1;

    // Without a screensaver service to poke (Hyprland has none), controller
    // use holds a logind idle inhibitor instead, let go a minute after the
    // last movement. hypridle and other idle daemons honour it.
    bool screensaver_missing = false;
    bool idle_pending = false;
    int idle_fd = -1;
    QTimer idle_release;
    void holdIdleInhibitor();
};
