// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <chiaki/discoveryservice.h>

#include <string.h>
#include <assert.h>
#include <stdlib.h>
#include <stdio.h>

#ifdef _WIN32
#include <ws2tcpip.h>
#else
#include <netinet/in.h>
#include <netdb.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#endif

static void *discovery_service_thread_func(void *user);
static void discovery_service_ping(ChiakiDiscoveryService *service);
static void discovery_service_drop_old_hosts(ChiakiDiscoveryService *service);
static void discovery_service_host_received(ChiakiDiscoveryHost *host, void *user);
static void discovery_service_report_state(ChiakiDiscoveryService *service);
static void discovery_service_init_unicast(ChiakiDiscoveryService *service, ChiakiDiscoveryServiceOptions *options);

CHIAKI_EXPORT ChiakiErrorCode chiaki_discovery_service_init(ChiakiDiscoveryService *service, ChiakiDiscoveryServiceOptions *options, ChiakiLog *log)
{
	service->log = log;
	service->options = *options;
	service->ping_index = 0;

	service->hosts = calloc(service->options.hosts_max, sizeof(ChiakiDiscoveryHost));
	if(!service->hosts)
		return CHIAKI_ERR_MEMORY;

	ChiakiErrorCode err;
	service->host_discovery_infos = calloc(service->options.hosts_max, sizeof(ChiakiDiscoveryServiceHostDiscoveryInfo));
	if(!service->host_discovery_infos)
	{
		err = CHIAKI_ERR_MEMORY;
		goto error_hosts;
	}

	service->hosts_count = 0;
	discovery_service_init_unicast(service, options);
	service->options.local_nets = NULL; // not kept, the caller owns them
	service->options.local_nets_num = 0;

	err = chiaki_mutex_init(&service->state_mutex, false);
	if(err != CHIAKI_ERR_SUCCESS)
		goto error_host_discovery_infos;

	service->options.send_addr = malloc(service->options.send_addr_size);
	if(!service->options.send_addr)
	{
		err = CHIAKI_ERR_MEMORY;
		goto error_state_mutex;
	}
	memcpy(service->options.send_addr, options->send_addr, service->options.send_addr_size);

	service->options.broadcast_addrs = NULL;
	service->options.broadcast_num = options->broadcast_num;
	if(options->broadcast_num > 0)
	{
		service->options.broadcast_addrs = malloc(service->options.broadcast_num * sizeof(struct sockaddr_storage));
		if(!service->options.broadcast_addrs)
		{
			err = CHIAKI_ERR_MEMORY;
			goto error_state_mutex;
		}
		memcpy(service->options.broadcast_addrs, options->broadcast_addrs, service->options.broadcast_num * sizeof(struct sockaddr_storage));
	}

	if(service->options.send_host)
	{
		service->options.send_host = strdup(service->options.send_host);
		if(!service->options.send_host)
		{
			err = CHIAKI_ERR_MEMORY;
			goto error_send_addr;
		}
	}

	err = chiaki_discovery_init(&service->discovery, log, ((struct sockaddr *)service->options.send_addr)->sa_family);
	if(err != CHIAKI_ERR_SUCCESS)
		goto error_send_addr;

	err = chiaki_bool_pred_cond_init(&service->stop_cond);
	if(err != CHIAKI_ERR_SUCCESS)
		goto error_discovery;

	err = chiaki_thread_create(&service->thread, discovery_service_thread_func, service);
	if(err != CHIAKI_ERR_SUCCESS)
		goto error_stop_cond;

	chiaki_thread_set_name(&service->thread, "Chiaki Discovery Service");

	return CHIAKI_ERR_SUCCESS;
error_stop_cond:
	chiaki_bool_pred_cond_fini(&service->stop_cond);
error_discovery:
	chiaki_discovery_fini(&service->discovery);
error_send_addr:
	free(service->options.broadcast_addrs);
	free(service->options.send_addr);
	free(service->options.send_host);
error_state_mutex:
	chiaki_mutex_fini(&service->state_mutex);
error_host_discovery_infos:
	free(service->host_discovery_infos);
error_hosts:
	free(service->hosts);
	return err;
}

CHIAKI_EXPORT void chiaki_discovery_service_fini(ChiakiDiscoveryService *service)
{
	chiaki_bool_pred_cond_signal(&service->stop_cond);
	chiaki_thread_join(&service->thread, NULL);
	chiaki_bool_pred_cond_fini(&service->stop_cond);
	chiaki_discovery_fini(&service->discovery);
	chiaki_mutex_fini(&service->state_mutex);
	free(service->options.send_addr);
	free(service->options.send_host);
	if(service->options.broadcast_addrs)
		free(service->options.broadcast_addrs);

	for(size_t i=0; i<service->hosts_count; i++)
	{
		ChiakiDiscoveryHost *host = &service->hosts[i];
#define FREE_STRING(name) free((char *)host->name);
		CHIAKI_DISCOVERY_HOST_STRING_FOREACH(FREE_STRING)
#undef FREE_STRING
	}

	free(service->host_discovery_infos);
	free(service->hosts);
}

static void *discovery_service_thread_func(void *user)
{
	ChiakiDiscoveryService *service = user;
	chiaki_thread_set_affinity(CHIAKI_THREAD_NAME_DISCOVERY_SVC);

	ChiakiErrorCode err = chiaki_bool_pred_cond_lock(&service->stop_cond);
	if(err != CHIAKI_ERR_SUCCESS)
		return NULL;

	ChiakiDiscoveryThread discovery_thread;
	err = chiaki_discovery_thread_start(&discovery_thread, &service->discovery, discovery_service_host_received, service);
	if(err != CHIAKI_ERR_SUCCESS)
		goto beach;

	err = chiaki_bool_pred_cond_timedwait(&service->stop_cond, service->options.ping_initial_ms);

	while(err == CHIAKI_ERR_TIMEOUT)
	{
		discovery_service_ping(service);
		err = chiaki_bool_pred_cond_timedwait(&service->stop_cond, service->options.ping_ms);
	}

	chiaki_discovery_thread_stop(&discovery_thread);

beach:
	chiaki_bool_pred_cond_unlock(&service->stop_cond);
	return NULL;
}

// A firewall that only lets in replies to packets sent straight to a host
// (ufw's default on Linux) drops a console's answer to a broadcast, and the
// console is never found. So hosts are also asked directly, as sparingly as
// that allows:
//
// - The consoles already known on every ping, on their own port only. They
//   are dropped after a few unanswered pings, so this can't be much rarer.
// - The neighbours the system already has a link address for every 10 s.
//   That causes no ARP traffic and finds whatever this machine has talked to
//   before.
// - Every address of the local networks in a sweep, which is what finds a
//   console for the first time. A sweep makes the system ask for the link
//   address of every host, so it is spread over a few pings, covers at most a
//   /24 per network and comes back ever more rarely: 10 s after the first,
//   then 20 s, 40 s and so on up to five minutes while nothing is known, and
//   every five minutes once a console is.
// - While broadcasts are seen to work, that is while consoles turn up that
//   nothing was sent to directly, only a sweep every half hour. That one is
//   kept because the evidence can be wrong: a firewall lets replies to
//   broadcasts in from hosts that were asked directly a moment ago, by this
//   run or the one before it, which looks just like broadcasts working.
//
// All intervals are in pings, which the callers send every 500 ms.
#define UNICAST_NEIGHBOURS_START_PING 2
#define UNICAST_SWEEP_START_PING 3
#define UNICAST_NEIGHBOURS_PINGS 20
#define UNICAST_SWEEP_CHUNK 64
#define UNICAST_SWEEP_DELAY_PINGS_MIN 20
#define UNICAST_SWEEP_DELAY_PINGS_MAX 600
#define UNICAST_SWEEP_DELAY_PINGS_KNOWN 600
#define UNICAST_SWEEP_DELAY_PINGS_BROADCAST 3600
// A reply this long after something was sent directly can't be due to it; the
// system gives up resolving a link address after about 3 s.
#define UNICAST_GUARD_PINGS 8
// How often a console may vanish while broadcasts were believed to work
// before they are no longer believed for good.
#define UNICAST_DISTRUST_MAX 2
#define UNICAST_KNOWN_MAX 64
#define UNICAST_NEIGHBOURS_MAX 128

CHIAKI_EXPORT bool chiaki_discovery_service_sweep_range(uint32_t addr, uint32_t prefix, uint32_t *first, uint32_t *last)
{
	if(!addr || prefix > 30)
		return false;
	if(prefix < 24)
		prefix = 24;
	uint32_t mask = 0xffffffffu << (32 - prefix);
	*first = (addr & mask) + 1;
	*last = (addr | ~mask) - 1;
	return true;
}

CHIAKI_EXPORT uint64_t chiaki_discovery_service_sweep_delay_pings(unsigned int sweeps_done, bool hosts_known, bool broadcast_works)
{
	if(broadcast_works)
		return UNICAST_SWEEP_DELAY_PINGS_BROADCAST;
	if(hosts_known)
		return UNICAST_SWEEP_DELAY_PINGS_KNOWN;
	uint64_t delay = UNICAST_SWEEP_DELAY_PINGS_MIN;
	for(unsigned int i = 1; i < sweeps_done && delay < UNICAST_SWEEP_DELAY_PINGS_MAX; i++)
		delay *= 2;
	return delay < UNICAST_SWEEP_DELAY_PINGS_MAX ? delay : UNICAST_SWEEP_DELAY_PINGS_MAX;
}

static void discovery_service_add_sweep_range(ChiakiDiscoveryService *service, uint32_t addr, uint32_t prefix, uint32_t own)
{
	ChiakiDiscoveryServiceSweepRange range;
	if(!chiaki_discovery_service_sweep_range(addr, prefix, &range.first, &range.last))
		return;
	uint32_t mask = prefix ? 0xffffffffu << (32 - prefix) : 0;
	range.net_first = (addr & mask) + 1;
	range.net_last = (addr | ~mask) - 1;
	range.own = own;
	for(size_t i = 0; i < service->sweep_ranges_count; i++)
	{
		// Two interfaces on one network are swept once.
		if(service->sweep_ranges[i].first == range.first && service->sweep_ranges[i].last == range.last)
			return;
	}
	if(service->sweep_ranges_count < CHIAKI_DISCOVERY_SERVICE_SWEEP_RANGES_MAX)
		service->sweep_ranges[service->sweep_ranges_count++] = range;
}

static void discovery_service_init_unicast(ChiakiDiscoveryService *service, ChiakiDiscoveryServiceOptions *options)
{
	service->broadcast_works = false;
	service->broadcast_distrust = 0;
	service->unicast_last_ping = 0;
	service->sweep_ranges_count = 0;
	service->sweep_active = false;
	service->sweep_range_cur = 0;
	service->sweep_addr_cur = 0;
	service->sweeps_done = 0;
	service->swept = false;
	service->sweep_last_ping = 0;
	service->resolve_next_ping = 0;
	service->resolve_failures = 0;
	service->neighbours_next_ping = UNICAST_NEIGHBOURS_START_PING;

	if(options->local_nets_set)
	{
		for(size_t i = 0; i < options->local_nets_num; i++)
			discovery_service_add_sweep_range(service, options->local_nets[i].addr, options->local_nets[i].prefix, options->local_nets[i].addr);
		return;
	}
	// Without the real networks, take the /24 below each broadcast address.
	for(size_t i = 0; i < options->broadcast_num; i++)
	{
		if(((struct sockaddr *)&options->broadcast_addrs[i])->sa_family != AF_INET)
			continue;
		uint32_t broadcast = ntohl(((struct sockaddr_in *)&options->broadcast_addrs[i])->sin_addr.s_addr);
		discovery_service_add_sweep_range(service, (broadcast & 0xffffff00) | 1, 24, 0);
	}
}

static void discovery_service_send_unicast(ChiakiDiscoveryService *service, uint32_t addr, bool ps4, bool ps5)
{
	struct sockaddr_in sa = { 0 };
	sa.sin_family = AF_INET;
	sa.sin_addr.s_addr = htonl(addr);
	ChiakiDiscoveryPacket packet = { 0 };
	packet.cmd = CHIAKI_DISCOVERY_CMD_SRCH;
	if(ps4)
	{
		packet.protocol_version = CHIAKI_DISCOVERY_PROTOCOL_VERSION_PS4;
		sa.sin_port = htons(CHIAKI_DISCOVERY_PORT_PS4);
		chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)&sa, sizeof(sa));
	}
	if(ps5)
	{
		packet.protocol_version = CHIAKI_DISCOVERY_PROTOCOL_VERSION_PS5;
		sa.sin_port = htons(CHIAKI_DISCOVERY_PORT_PS5);
		chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)&sa, sizeof(sa));
	}
}

static bool discovery_service_addr_in(uint32_t addr, const uint32_t *addrs, size_t count)
{
	for(size_t i = 0; i < count; i++)
	{
		if(addrs[i] == addr)
			return true;
	}
	return false;
}

/**
 * The hosts on the local networks that the system has a link address for.
 * @return count of addresses written to addrs, in host byte order
 */
static size_t discovery_service_neighbours(ChiakiDiscoveryService *service, uint32_t *addrs, size_t addrs_max)
{
	size_t count = 0;
#if defined(__linux__)
	FILE *f = fopen("/proc/net/arp", "r");
	if(!f)
		return 0;
	char line[256];
	// IP address       HW type     Flags       HW address            Mask     Device
	while(count < addrs_max && fgets(line, sizeof(line), f))
	{
		char ip[64];
		char hw[64];
		unsigned int hw_type;
		unsigned int flags;
		if(sscanf(line, "%63s 0x%x 0x%x %63s", ip, &hw_type, &flags, hw) != 4)
			continue;
		if(!(flags & 0x2) || !strcmp(hw, "00:00:00:00:00:00")) // 0x2 is ATF_COM, a complete entry
			continue;
		struct in_addr in;
		if(inet_pton(AF_INET, ip, &in) != 1)
			continue;
		uint32_t addr = ntohl(in.s_addr);
		for(size_t i = 0; i < service->sweep_ranges_count; i++)
		{
			ChiakiDiscoveryServiceSweepRange *range = &service->sweep_ranges[i];
			if(addr < range->net_first || addr > range->net_last || addr == range->own)
				continue;
			if(!discovery_service_addr_in(addr, addrs, count))
				addrs[count++] = addr;
			break;
		}
	}
	fclose(f);
#else
	(void)service;
	(void)addrs;
	(void)addrs_max;
#endif
	return count;
}

static void discovery_service_ping_unicast(ChiakiDiscoveryService *service)
{
	if(!service->sweep_ranges_count)
		return;

	uint32_t known[UNICAST_KNOWN_MAX];
	bool known_ps4[UNICAST_KNOWN_MAX];
	bool known_ps5[UNICAST_KNOWN_MAX];
	size_t known_count = 0;
	ChiakiErrorCode err = chiaki_mutex_lock(&service->state_mutex);
	assert(err == CHIAKI_ERR_SUCCESS);
	uint64_t ping_index = service->ping_index;
	bool broadcast_works = service->broadcast_works;
	for(size_t i = 0; i < service->hosts_count && known_count < UNICAST_KNOWN_MAX; i++)
	{
		struct in_addr in;
		if(!service->hosts[i].host_addr || inet_pton(AF_INET, service->hosts[i].host_addr, &in) != 1)
			continue;
		const char *type = service->hosts[i].host_type;
		known_ps4[known_count] = !type || strcmp(type, "PS5") != 0;
		known_ps5[known_count] = !type || strcmp(type, "PS4") != 0;
		known[known_count++] = ntohl(in.s_addr);
	}
	chiaki_mutex_unlock(&service->state_mutex);

	for(size_t i = 0; i < known_count && !broadcast_works; i++)
		discovery_service_send_unicast(service, known[i], known_ps4[i], known_ps5[i]);

	bool sent = false;
	if(!broadcast_works && ping_index >= service->neighbours_next_ping)
	{
		service->neighbours_next_ping = ping_index + UNICAST_NEIGHBOURS_PINGS;
		uint32_t neighbours[UNICAST_NEIGHBOURS_MAX];
		size_t neighbours_count = discovery_service_neighbours(service, neighbours, UNICAST_NEIGHBOURS_MAX);
		for(size_t i = 0; i < neighbours_count; i++)
		{
			if(discovery_service_addr_in(neighbours[i], known, known_count))
				continue;
			discovery_service_send_unicast(service, neighbours[i], true, true);
			sent = true;
		}
	}

	// Worked out anew on every ping, as what is known changes between sweeps.
	uint64_t sweep_due = service->swept || broadcast_works
		? service->sweep_last_ping + chiaki_discovery_service_sweep_delay_pings(service->sweeps_done, known_count > 0, broadcast_works)
		: UNICAST_SWEEP_START_PING;
	if(!service->sweep_active && ping_index >= sweep_due)
	{
		service->sweep_active = true;
		service->sweep_range_cur = 0;
		service->sweep_addr_cur = service->sweep_ranges[0].first;
	}
	if(service->sweep_active)
	{
		size_t budget = UNICAST_SWEEP_CHUNK;
		while(budget && service->sweep_range_cur < service->sweep_ranges_count)
		{
			ChiakiDiscoveryServiceSweepRange *range = &service->sweep_ranges[service->sweep_range_cur];
			if(service->sweep_addr_cur > range->last)
			{
				service->sweep_range_cur++;
				if(service->sweep_range_cur < service->sweep_ranges_count)
					service->sweep_addr_cur = service->sweep_ranges[service->sweep_range_cur].first;
				continue;
			}
			uint32_t addr = service->sweep_addr_cur++;
			if(addr == range->own || discovery_service_addr_in(addr, known, known_count))
				continue;
			discovery_service_send_unicast(service, addr, true, true);
			sent = true;
			budget--;
		}
		if(service->sweep_range_cur >= service->sweep_ranges_count)
		{
			service->sweep_active = false;
			service->swept = true;
			service->sweep_last_ping = ping_index;
			if(known_count)
				service->sweeps_done = 0;
			else
				service->sweeps_done++;
		}
	}

	if(sent)
	{
		err = chiaki_mutex_lock(&service->state_mutex);
		assert(err == CHIAKI_ERR_SUCCESS);
		service->unicast_last_ping = ping_index;
		chiaki_mutex_unlock(&service->state_mutex);
	}
}

static void discovery_service_ping(ChiakiDiscoveryService *service)
{
	ChiakiErrorCode err = chiaki_mutex_lock(&service->state_mutex);
	assert(err == CHIAKI_ERR_SUCCESS);

	service->ping_index++;
	size_t hosts_count_before = service->hosts_count;
	discovery_service_drop_old_hosts(service);
	if(service->hosts_count < hosts_count_before)
	{
		if(service->broadcast_works)
		{
			// It may only have looked as if broadcasts worked, go back to asking directly.
			service->broadcast_works = false;
			service->broadcast_distrust++;
			CHIAKI_LOGI(service->log, "Discovery Service lost a host while relying on broadcasts, asking hosts directly again");
		}
		// Look at the neighbours right away; with nothing left known the next
		// sweep is also at most 10 s after the last one instead of five minutes.
		service->neighbours_next_ping = 0;
	}
	uint64_t ping_index = service->ping_index;

	chiaki_mutex_unlock(&service->state_mutex);

	if(service->options.send_host)
	{
		// A name that doesn't resolve is tried again after 1 s, 2 s, 4 s and so
		// on up to a minute, not on every ping: the lookup can block for long,
		// and stopping the service has to wait for it.
		if(ping_index < service->resolve_next_ping)
			return;
		uint64_t resolve_delay = 2;
		for(unsigned int i = 0; i < service->resolve_failures && resolve_delay < 120; i++)
			resolve_delay *= 2;
		service->resolve_next_ping = ping_index + (resolve_delay < 120 ? resolve_delay : 120);
		service->resolve_failures++;

		struct addrinfo *host_addrinfos;
		struct addrinfo hints;
		memset(&hints, 0, sizeof(hints));
		hints.ai_socktype = SOCK_DGRAM;
		hints.ai_family = ((struct sockaddr *)service->options.send_addr)->sa_family;
		int r = getaddrinfo(service->options.send_host, NULL, &hints, &host_addrinfos);
		if(r != 0)
		{
			CHIAKI_LOGE(service->log, "getaddrinfo failed");
			return;
		}

		bool ok = false;
		for(struct addrinfo *ai=host_addrinfos; ai; ai=ai->ai_next)
		{
			if(ai->ai_family != AF_INET && ai->ai_family != AF_INET6)
				continue;
			ok = true;
			memcpy(service->options.send_addr, ai->ai_addr, ai->ai_addrlen);
		}
		freeaddrinfo(host_addrinfos);

		if(!ok)
		{
			CHIAKI_LOGE(service->log, "Failed to get addr for hostname");
			return;
		}

		free(service->options.send_host);
		service->options.send_host = NULL;
	}

	// CHIAKI_LOGV(service->log, "Discovery Service sending ping");
	ChiakiDiscoveryPacket packet = { 0 };
	bool send_extra_broadcast = false;
	packet.cmd = CHIAKI_DISCOVERY_CMD_SRCH;
	packet.protocol_version = CHIAKI_DISCOVERY_PROTOCOL_VERSION_PS4;
	if(((struct sockaddr *)service->options.send_addr)->sa_family == AF_INET)
	{
		((struct sockaddr_in *)service->options.send_addr)->sin_port = htons(CHIAKI_DISCOVERY_PORT_PS4);
		if(((struct sockaddr_in *)service->options.send_addr)->sin_addr.s_addr == 0xffffffff)
			send_extra_broadcast = true;
	}
	else if(((struct sockaddr *)service->options.send_addr)->sa_family == AF_INET6)
		((struct sockaddr_in6 *)service->options.send_addr)->sin6_port = htons(CHIAKI_DISCOVERY_PORT_PS4);
	else
	{
		CHIAKI_LOGE(service->log, "Discovery Service send_addr has unknown sa_family");
		return;
	}
	err = chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)service->options.send_addr, service->options.send_addr_size);
	if(err != CHIAKI_ERR_SUCCESS)
		CHIAKI_LOGE(service->log, "Discovery Service failed to send ping for PS4");
	if(send_extra_broadcast)
	{
		for(int i = 0; i < service->options.broadcast_num; i++)
		{
			((struct sockaddr_in *)(&service->options.broadcast_addrs[i]))->sin_port = htons(CHIAKI_DISCOVERY_PORT_PS4);
			err = chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)&service->options.broadcast_addrs[i], service->options.send_addr_size);
			if(err != CHIAKI_ERR_SUCCESS)
				CHIAKI_LOGE(service->log, "Discovery Service failed to send extra broadcast ping for PS4");
			else
			{
				char addr_string[INET_ADDRSTRLEN];
				if (!inet_ntop(((struct sockaddr_in *)(&service->options.broadcast_addrs[i]))->sin_family, &(((struct sockaddr_in *)(&service->options.broadcast_addrs[i]))->sin_addr), addr_string, sizeof(addr_string)))
					CHIAKI_LOGE(service->log, "Discovery Service error with inet_ntop");
				// else
				// 	CHIAKI_LOGV(service->log, "Discovery Service pinged %s", addr_string);
			}
		}
	}
	packet.protocol_version = CHIAKI_DISCOVERY_PROTOCOL_VERSION_PS5;
	if(((struct sockaddr *)service->options.send_addr)->sa_family == AF_INET)
		((struct sockaddr_in *)service->options.send_addr)->sin_port = htons(CHIAKI_DISCOVERY_PORT_PS5);
	else if(((struct sockaddr *)service->options.send_addr)->sa_family == AF_INET6)
		((struct sockaddr_in6 *)service->options.send_addr)->sin6_port = htons(CHIAKI_DISCOVERY_PORT_PS5);
	err = chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)service->options.send_addr, service->options.send_addr_size);
	if(err != CHIAKI_ERR_SUCCESS)
		CHIAKI_LOGE(service->log, "Discovery Service failed to send ping for PS5");
	if(send_extra_broadcast)
	{
		for(int i = 0; i < service->options.broadcast_num; i++)
		{
			((struct sockaddr_in *)(&service->options.broadcast_addrs[i]))->sin_port = htons(CHIAKI_DISCOVERY_PORT_PS5);
			err = chiaki_discovery_send(&service->discovery, &packet, (struct sockaddr *)&service->options.broadcast_addrs[i], service->options.send_addr_size);
			if(err != CHIAKI_ERR_SUCCESS)
				CHIAKI_LOGE(service->log, "Discovery Service failed to send extra broadcast ping for PS5");
		}
	}
	if(send_extra_broadcast)
		discovery_service_ping_unicast(service);
}

static void discovery_service_drop_old_hosts(ChiakiDiscoveryService *service)
{
	// service->state_mutex must be locked

	bool change = false;

	for(size_t i=0; i<service->hosts_count; i++)
	{
		if(service->host_discovery_infos[i].last_ping_index + service->options.host_drop_pings >= service->ping_index)
			continue;

		ChiakiDiscoveryHost *host = &service->hosts[i];
		CHIAKI_LOGI(service->log, "Discovery Service: Host with id %s is no longer available", host->host_id ? host->host_id : "");

#define FREE_STRING(name) do { free((char *)host->name); } while(0)
		CHIAKI_DISCOVERY_HOST_STRING_FOREACH(FREE_STRING)
#undef FREE_STRING

		if(i < service->hosts_count - 1)
		{
			memmove(service->host_discovery_infos + i,
					service->host_discovery_infos + i + 1,
					sizeof(ChiakiDiscoveryServiceHostDiscoveryInfo) * (service->hosts_count - i - 1));

			memmove(service->hosts + i,
					service->hosts + i + 1,
					sizeof(ChiakiDiscoveryHost) * (service->hosts_count - i - 1));
		}

		change = true;
		if(i > 0)
			i--;
		service->hosts_count--;
	}

	if(change)
		discovery_service_report_state(service);
}

static void discovery_service_host_received(ChiakiDiscoveryHost *host, void *user)
{
	ChiakiDiscoveryService *service = user;

	ChiakiErrorCode err = chiaki_mutex_lock(&service->state_mutex);
	assert(err == CHIAKI_ERR_SUCCESS);

	if(!host->host_id)
	{
		CHIAKI_LOGE(service->log, "Discovery Service received host without id");
		chiaki_mutex_unlock(&service->state_mutex);
		return;
	}
	// CHIAKI_LOGV(service->log, "Discovery Service Received host with id %s", host->host_id);

	bool change = false;

	size_t index = SIZE_MAX;
	for(size_t i=0; i<service->hosts_count; i++)
	{
		if(!service->hosts[i].host_id)
			continue;

		if(strcmp(service->hosts[i].host_id, host->host_id) == 0)
		{
			index = i;
			break;
		}
	}

	if(index == SIZE_MAX)
	{
		if(service->hosts_count == service->options.hosts_max)
		{
			CHIAKI_LOGE(service->log, "Discovery Service received new host, but no space available");
			goto rzcon;
		}

		CHIAKI_LOGI(service->log, "Discovery Service detected new host with id %s", host->host_id);

		change = true;
		index = service->hosts_count++;
		memset(&service->hosts[index], 0, sizeof(ChiakiDiscoveryHost));

		bool unicast_recent = service->unicast_last_ping && service->ping_index <= service->unicast_last_ping + UNICAST_GUARD_PINGS;
		if(service->broadcast_works && unicast_recent)
		{
			// Broadcasts were believed to work, yet it took a sweep to find this host.
			service->broadcast_works = false;
			service->broadcast_distrust++;
			CHIAKI_LOGI(service->log, "Discovery Service found a host only by asking it directly, no longer relying on broadcasts");
		}
		else if(!service->broadcast_works && !unicast_recent && service->sweep_ranges_count
			&& service->broadcast_distrust < UNICAST_DISTRUST_MAX)
		{
			// Nothing was sent to this host directly of late, so it answered a broadcast.
			service->broadcast_works = true;
			CHIAKI_LOGI(service->log, "Discovery Service found a host by broadcast, rarely asking hosts directly");
		}
	}

	service->host_discovery_infos[index].last_ping_index = service->ping_index;

	ChiakiDiscoveryHost *host_slot = &service->hosts[index];

	if(host_slot->state != host->state || host_slot->host_request_port != host->host_request_port)
		change = true;

	host_slot->state = host->state;
	host_slot->host_request_port = host->host_request_port;

#define UPDATE_STRING(name) do { \
		if(host_slot->name && host->name && strcmp(host_slot->name, host->name) == 0) \
            break; \
		if(!host_slot->name && !host->name) \
			break; \
		change = true; \
		if(host_slot->name) \
			free((char *)host_slot->name); \
		if(host->name) \
			host_slot->name = strdup(host->name); \
		else \
			host_slot->name = NULL; \
	} while(0)

	CHIAKI_DISCOVERY_HOST_STRING_FOREACH(UPDATE_STRING)

#undef UPDATE_STRING

	if(change)
		discovery_service_report_state(service);

rzcon:
	chiaki_mutex_unlock(&service->state_mutex);
}

static void discovery_service_report_state(ChiakiDiscoveryService *service)
{
	// service->state_mutex must be locked
	if(service->options.cb)
		service->options.cb(service->hosts, service->hosts_count, service->options.cb_user);
}
