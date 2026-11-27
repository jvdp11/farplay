// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include "guiwatchdog.h"

#include <QCoreApplication>

#ifdef Q_OS_LINUX

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QTimer>

#include <atomic>
#include <chrono>
#include <thread>

#include <dirent.h>
#include <execinfo.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

namespace {

std::atomic<long long> last_beat{0};
int stall_fd = -1;

long long nowMs()
{
    using namespace std::chrono;
    return duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count();
}

// Runs in the thread that was signalled and writes its stack.
void dumpStack(int)
{
    if (stall_fd < 0)
        return;
    char comm[32] = "?";
    char path[64];
    snprintf(path, sizeof(path), "/proc/thread-self/comm");
    int fd = open(path, O_RDONLY);
    if (fd >= 0) {
        ssize_t n = read(fd, comm, sizeof(comm) - 1);
        if (n > 0)
            comm[n - 1] = '\0';
        close(fd);
    }
    dprintf(stall_fd, "-- thread %ld (%s)\n", (long)syscall(SYS_gettid), comm);
    void *frames[48];
    const int count = backtrace(frames, 48);
    backtrace_symbols_fd(frames, count, stall_fd);
}

// The interface thread, and the threads it tends to wait for. Network and
// decoder threads are left alone: a signal would interrupt their system calls.
void signalThreads()
{
    const pid_t pid = getpid();
    DIR *dir = opendir("/proc/self/task");
    if (!dir)
        return;
    while (dirent *entry = readdir(dir)) {
        const pid_t tid = atoi(entry->d_name);
        if (tid <= 0)
            continue;
        char path[64], comm[32] = "";
        snprintf(path, sizeof(path), "/proc/self/task/%d/comm", tid);
        int fd = open(path, O_RDONLY);
        if (fd >= 0) {
            ssize_t n = read(fd, comm, sizeof(comm) - 1);
            if (n > 0)
                comm[n - 1] = '\0';
            close(fd);
        }
        if (tid == pid || strstr(comm, "render") || strstr(comm, "Render") || strstr(comm, "QSG")
            || strstr(comm, "Deferred") || strstr(comm, "Pacer") || strstr(comm, "frame")) {
            syscall(SYS_tgkill, pid, tid, SIGUSR2);
            std::this_thread::sleep_for(std::chrono::milliseconds(30));
        }
    }
    closedir(dir);
}

} // namespace

void startGuiWatchdog(QCoreApplication &app)
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + "/log";
    QDir().mkpath(dir);
    stall_fd = open(QFile::encodeName(dir + "/gui-stalls.log").constData(), O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0600);
    if (stall_fd < 0)
        return;
    dprintf(stall_fd, "\n#### started %s\n", QDateTime::currentDateTime().toString(Qt::ISODate).toUtf8().constData());

    // The first backtrace() loads libgcc; doing that inside a signal handler can deadlock.
    void *prime[2];
    backtrace(prime, 2);

    struct sigaction action = {};
    action.sa_handler = dumpStack;
    action.sa_flags = SA_RESTART;
    sigaction(SIGUSR2, &action, nullptr);

    last_beat = nowMs();
    auto *beat = new QTimer(&app);
    beat->setInterval(50);
    QObject::connect(beat, &QTimer::timeout, &app, [] { last_beat = nowMs(); });
    beat->start();

    std::thread([] {
        bool stalled = false;
        int dumps = 0;
        long long since = 0;
        for (;;) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            const long long late = nowMs() - last_beat;
            if (late > 500 && !stalled) {
                stalled = true;
                since = last_beat;
                // A handful of dumps says where the time goes; more would only fill the file.
                if (dumps++ < 8) {
                    dprintf(stall_fd, "\n== interface thread silent for %lld ms\n", late);
                    signalThreads();
                }
            } else if (late < 200 && stalled) {
                stalled = false;
                dprintf(stall_fd, "== answered again after %lld ms\n", nowMs() - since);
            } else if (stalled && late > 2500 && dumps < 8 && (late / 100) % 20 == 0) {
                // Still stuck: a second look shows whether it moved on.
                dumps++;
                dprintf(stall_fd, "\n== still silent after %lld ms\n", late);
                signalThreads();
            }
        }
    }).detach();
}

#else

void startGuiWatchdog(QCoreApplication &) {}

#endif
