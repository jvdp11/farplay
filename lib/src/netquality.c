// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <chiaki/netquality.h>

#include <string.h>

static void cap(uint32_t *value, uint32_t max)
{
	if(*value > max)
		*value = max;
}

CHIAKI_EXPORT bool chiaki_auto_quality_pick(const ChiakiAutoQualityInput *in, unsigned int *width, unsigned int *height, unsigned int *bitrate)
{
	const unsigned int width_in = *width;
	const unsigned int height_in = *height;
	const unsigned int bitrate_in = *bitrate;

	uint32_t limit = bitrate_in;
	if(in->rtt_us >= 80000)
		cap(&limit, 6000);
	else if(in->rtt_us >= 40000)
		cap(&limit, 10000);
	else if(in->rtt_us >= 20000)
		cap(&limit, 15000);

	uint32_t mtu = in->mtu_in;
	if(in->mtu_out && (!mtu || in->mtu_out < mtu))
		mtu = in->mtu_out;
	if(mtu && mtu < 1100)
		cap(&limit, 10000);
	else if(mtu && mtu < 1300)
		cap(&limit, 15000);

	if(in->bitrate_limit)
		cap(&limit, in->bitrate_limit);

	if(limit < CHIAKI_NETQUALITY_BITRATE_MIN)
		limit = CHIAKI_NETQUALITY_BITRATE_MIN;
	if(limit > bitrate_in)
		limit = bitrate_in; // wanted even less than the minimum
	*bitrate = limit;

	// The presets, and the least bitrate each is still worth asking for
	static const struct { unsigned int width, height; uint32_t bitrate_min; } steps[] = {
		{ 1920, 1080, 10000 },
		{ 1280, 720, 6000 },
		{ 960, 540, 3000 },
		{ 640, 360, 0 },
	};
	// A resolution wanted at a low bitrate is the user's choice and stays.
	for(size_t i = 0; limit < bitrate_in && i < sizeof(steps) / sizeof(steps[0]); i++)
	{
		if(steps[i].height > height_in)
			continue;
		if(steps[i].height < height_in && limit >= steps[i].bitrate_min)
		{
			*width = steps[i].width;
			*height = steps[i].height;
			break;
		}
		if(steps[i].height == height_in && limit >= steps[i].bitrate_min)
			break; // stays as wanted
	}

	return *width != width_in || *height != height_in || *bitrate != bitrate_in;
}

CHIAKI_EXPORT uint32_t chiaki_auto_quality_learn(uint32_t limit, uint32_t bitrate_used, uint32_t bitrate_wanted, uint64_t session_ms, uint64_t degraded_ms)
{
	if(session_ms < 60000 || !bitrate_used)
		return limit;

	if(degraded_ms >= 60000 || degraded_ms * 10 >= session_ms)
	{
		uint32_t lowered = (uint32_t)((uint64_t)bitrate_used * 3 / 4);
		if(lowered < CHIAKI_NETQUALITY_BITRATE_MIN)
			lowered = CHIAKI_NETQUALITY_BITRATE_MIN;
		if(limit && limit < lowered)
			return limit;
		return lowered;
	}

	if(limit && !degraded_ms && session_ms >= 300000)
	{
		uint64_t raised = (uint64_t)limit * 5 / 4;
		if(raised >= bitrate_wanted)
			return 0;
		return (uint32_t)raised;
	}

	return limit;
}

CHIAKI_EXPORT void chiaki_loss_monitor_init(ChiakiLossMonitor *monitor)
{
	memset(monitor, 0, sizeof(*monitor));
}

CHIAKI_EXPORT bool chiaki_loss_monitor_push(ChiakiLossMonitor *monitor, uint64_t received, uint64_t lost)
{
	uint64_t total = received + lost;
	bool bad = total > 0 && lost * 100 >= total * CHIAKI_LOSS_MONITOR_BAD_PERCENT;

	monitor->history = ((monitor->history << 1) | (bad ? 1 : 0)) & ((1u << CHIAKI_LOSS_MONITOR_WINDOW) - 1);
	monitor->good_streak = bad ? 0 : monitor->good_streak + 1;

	unsigned int bad_count = 0;
	for(uint32_t h = monitor->history; h; h >>= 1)
		bad_count += h & 1;

	if(!monitor->degraded && bad_count >= CHIAKI_LOSS_MONITOR_ENTER)
	{
		monitor->degraded = true;
		monitor->degraded_count++;
	}
	else if(monitor->degraded && monitor->good_streak >= CHIAKI_LOSS_MONITOR_LEAVE)
		monitor->degraded = false;

	monitor->intervals++;
	if(monitor->degraded)
		monitor->degraded_intervals++;
	return monitor->degraded;
}

CHIAKI_EXPORT bool chiaki_netquality_addr_is_local(const uint8_t *addr, size_t addr_size)
{
	static const uint8_t v4_mapped[12] = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xff };
	if(addr_size == 16 && memcmp(addr, v4_mapped, sizeof(v4_mapped)) == 0)
	{
		addr += 12;
		addr_size = 4;
	}
	if(addr_size == 4)
	{
		return addr[0] == 10
			|| (addr[0] == 172 && (addr[1] & 0xf0) == 16)
			|| (addr[0] == 192 && addr[1] == 168)
			|| (addr[0] == 169 && addr[1] == 254);
	}
	if(addr_size == 16)
	{
		return (addr[0] & 0xfe) == 0xfc // unique local, fc00::/7
			|| (addr[0] == 0xfe && (addr[1] & 0xc0) == 0x80); // link-local, fe80::/10
	}
	return false;
}

CHIAKI_EXPORT bool chiaki_netquality_local_path_suspicious(uint64_t rtt_us, uint32_t mtu_in, uint32_t mtu_out)
{
	// Wired and wireless networks at home pass 1454 and answer within a few
	// milliseconds. VPN tunnels have MTUs of 1420 and less.
	return (mtu_in && mtu_in < 1400) || (mtu_out && mtu_out < 1400) || rtt_us >= 30000;
}
