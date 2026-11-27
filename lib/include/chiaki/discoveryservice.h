// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL


#ifndef CHIAKI_DISCOVERYSERVICE_H
#define CHIAKI_DISCOVERYSERVICE_H

#include "discovery.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef void (*ChiakiDiscoveryServiceCb)(ChiakiDiscoveryHost *hosts, size_t hosts_count, void *user);

/**
 * A local IPv4 network the service may look for consoles on directly.
 */
typedef struct chiaki_discovery_service_local_net_t
{
	uint32_t addr; // this machine's address on it, host byte order
	uint8_t prefix; // length of the network prefix in bits
} ChiakiDiscoveryServiceLocalNet;

typedef struct chiaki_discovery_service_options_t
{
	size_t hosts_max;
	uint64_t host_drop_pings;
	uint64_t ping_ms;
	uint64_t ping_initial_ms;
	struct sockaddr_storage *send_addr;
	size_t send_addr_size;
	struct sockaddr_storage *broadcast_addrs;
	size_t broadcast_num;
	ChiakiDiscoveryServiceLocalNet *local_nets;
	size_t local_nets_num;
	bool local_nets_set; // false: local_nets is ignored and a /24 below each broadcast address assumed
	char *send_host;
	ChiakiDiscoveryServiceCb cb;
	void *cb_user;
} ChiakiDiscoveryServiceOptions;

typedef struct chiaki_discovery_service_host_discovery_info_t
{
	uint64_t last_ping_index;
} ChiakiDiscoveryServiceHostDiscoveryInfo;

typedef struct chiaki_discovery_service_sweep_range_t
{
	uint32_t first; // first and last address asked in a sweep, host byte order
	uint32_t last;
	uint32_t net_first; // the whole network, for picking neighbours
	uint32_t net_last;
	uint32_t own; // this machine's address or 0
} ChiakiDiscoveryServiceSweepRange;

#define CHIAKI_DISCOVERY_SERVICE_SWEEP_RANGES_MAX 8

typedef struct chiaki_discovery_service_t
{
	ChiakiLog *log;
	ChiakiDiscoveryServiceOptions options;
	ChiakiDiscovery discovery;

	uint64_t ping_index;
	ChiakiDiscoveryHost *hosts;
	ChiakiDiscoveryServiceHostDiscoveryInfo *host_discovery_infos;
	size_t hosts_count;
	ChiakiMutex state_mutex;

	// Asking hosts directly, see discoveryservice.c
	bool broadcast_works; // guarded by state_mutex
	unsigned int broadcast_distrust; // guarded by state_mutex
	uint64_t unicast_last_ping; // guarded by state_mutex
	// the rest is only touched by the service thread
	bool swept; // whether any sweep has finished
	uint64_t sweep_last_ping; // when the last one did
	unsigned int sweeps_done; // sweeps in a row that left no console known
	uint64_t neighbours_next_ping;
	uint64_t resolve_next_ping; // for a send_host that doesn't resolve
	unsigned int resolve_failures;
	ChiakiDiscoveryServiceSweepRange sweep_ranges[CHIAKI_DISCOVERY_SERVICE_SWEEP_RANGES_MAX];
	size_t sweep_ranges_count;
	bool sweep_active;
	size_t sweep_range_cur;
	uint32_t sweep_addr_cur;

	ChiakiThread thread;
	ChiakiBoolPredCond stop_cond;
} ChiakiDiscoveryService;

CHIAKI_EXPORT ChiakiErrorCode chiaki_discovery_service_init(ChiakiDiscoveryService *service, ChiakiDiscoveryServiceOptions *options, ChiakiLog *log);
CHIAKI_EXPORT void chiaki_discovery_service_fini(ChiakiDiscoveryService *service);

/**
 * The addresses to ask one by one on a local network, in host byte order.
 * Networks smaller than a /24 are covered whole, larger ones only for the
 * /24 around addr, so that a sweep never touches more than 254 addresses.
 *
 * @param addr this machine's address on the network
 * @return false if the network has no other hosts to ask
 */
CHIAKI_EXPORT bool chiaki_discovery_service_sweep_range(uint32_t addr, uint32_t prefix, uint32_t *first, uint32_t *last);

/**
 * How many pings to wait after a finished sweep before starting the next one.
 */
CHIAKI_EXPORT uint64_t chiaki_discovery_service_sweep_delay_pings(unsigned int sweeps_done, bool hosts_known, bool broadcast_works);

#ifdef __cplusplus
}
#endif

#endif //CHIAKI_DISCOVERYSERVICE_H
