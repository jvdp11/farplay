// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#ifndef CHIAKI_NETQUALITY_H
#define CHIAKI_NETQUALITY_H

#include "common.h"

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Decisions about stream quality from what is measured of the network.
 * Everything in here is plain arithmetic without any I/O.
 *
 * What the protocol leaves to the client is little: resolution, frame rate
 * and bitrate are asked for once, in the launch spec that follows Senkusha's
 * measurement of round trip time and MTU, and can't be asked for again
 * without a new session. During the stream the console picks its own bitrate
 * and the client's only say in that is the packet loss it reports.
 */

#define CHIAKI_NETQUALITY_MTU_FULL 1454 // the most Senkusha tests for
#define CHIAKI_NETQUALITY_BITRATE_MIN 2000 // kbps, the 360p preset

typedef struct chiaki_auto_quality_input_t
{
	uint64_t rtt_us; // 0 if not measured
	uint32_t mtu_in; // 0 if not measured
	uint32_t mtu_out; // 0 if not measured
	uint32_t bitrate_limit; // kbps learned from earlier sessions, 0 for none
} ChiakiAutoQualityInput;

/**
 * Lower a wanted video profile to what the measured connection is likely to
 * carry. Never raises anything: what comes in is the ceiling.
 *
 * The bitrate is capped by round trip time (15000 kbps from 20 ms, 10000
 * from 40 ms, 6000 from 80 ms), by MTU (15000 below 1300, 10000 below 1100,
 * as a small MTU means a tunnel) and by bitrate_limit. The resolution then
 * drops until the bitrate suits it: 1080p wants 10000 kbps, 720p 6000, 540p
 * 3000.
 *
 * @param width in: wanted, out: picked
 * @param height in: wanted, out: picked
 * @param bitrate in: wanted, out: picked, in kbps
 * @return whether anything was lowered
 */
CHIAKI_EXPORT bool chiaki_auto_quality_pick(const ChiakiAutoQualityInput *in, unsigned int *width, unsigned int *height, unsigned int *bitrate);

/**
 * Bitrate limit to remember for the next session with a console, from how
 * this one went.
 *
 * A session with sustained packet loss for a tenth of its time or a minute
 * in all lowers the limit to three quarters of the bitrate it ran at. A
 * session of five minutes or more without any raises an existing limit by a
 * quarter, and drops it once it reaches the wanted bitrate. Sessions under a
 * minute say nothing.
 *
 * @param limit the limit so far in kbps, 0 for none
 * @param bitrate_used what this session asked the console for
 * @param bitrate_wanted what the user's settings ask for
 * @param degraded_ms time spent with sustained loss, see ChiakiLossMonitor
 * @return the new limit in kbps, 0 for none
 */
CHIAKI_EXPORT uint32_t chiaki_auto_quality_learn(uint32_t limit, uint32_t bitrate_used, uint32_t bitrate_wanted, uint64_t session_ms, uint64_t degraded_ms);

#define CHIAKI_LOSS_MONITOR_WINDOW 15 // intervals looked back over, 3 s
#define CHIAKI_LOSS_MONITOR_BAD_PERCENT 2 // loss that makes an interval a bad one
#define CHIAKI_LOSS_MONITOR_ENTER 8 // bad intervals in the window to call loss sustained
#define CHIAKI_LOSS_MONITOR_LEAVE 50 // good intervals in a row to call it over, 10 s

/**
 * Tells sustained packet loss from a burst, fed once per congestion control
 * interval of 200 ms. Loss is sustained once more than half of the last 3 s
 * lost 2 % or more, and stays so until 10 s have passed without such an
 * interval, so that a single burst never counts and a link that keeps
 * dropping doesn't flip back and forth.
 */
typedef struct chiaki_loss_monitor_t
{
	uint32_t history; // one bit per interval, newest lowest, set if bad
	uint32_t good_streak;
	bool degraded;
	uint64_t intervals;
	uint64_t degraded_intervals;
	uint64_t degraded_count; // times sustained loss set in
} ChiakiLossMonitor;

CHIAKI_EXPORT void chiaki_loss_monitor_init(ChiakiLossMonitor *monitor);

/**
 * @return whether loss is sustained after this interval
 */
CHIAKI_EXPORT bool chiaki_loss_monitor_push(ChiakiLossMonitor *monitor, uint64_t received, uint64_t lost);

/**
 * Whether an address is one of a private or link-local network, where
 * anything but a full MTU and a short round trip is suspicious.
 * @param addr 4 bytes for IPv4 or 16 for IPv6, in network byte order
 */
CHIAKI_EXPORT bool chiaki_netquality_addr_is_local(const uint8_t *addr, size_t addr_size);

/**
 * Whether measurements towards a local address look like the traffic leaves
 * the local network on the way, as with a VPN that has a route for it.
 */
CHIAKI_EXPORT bool chiaki_netquality_local_path_suspicious(uint64_t rtt_us, uint32_t mtu_in, uint32_t mtu_out);

#ifdef __cplusplus
}
#endif

#endif // CHIAKI_NETQUALITY_H
