// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#pragma once

class QCoreApplication;

// Notices when the interface thread stops answering for more than half a
// second and writes where it and the render thread were to
// <app data>/log/gui-stalls.log, so a freeze can be traced after the fact.
void startGuiWatchdog(QCoreApplication &app);
