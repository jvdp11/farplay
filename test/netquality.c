// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <munit.h>

#include <chiaki/netquality.h>

static bool pick(uint64_t rtt_us, uint32_t mtu_in, uint32_t mtu_out, uint32_t limit, unsigned int *width, unsigned int *height, unsigned int *bitrate)
{
	ChiakiAutoQualityInput in = { 0 };
	in.rtt_us = rtt_us;
	in.mtu_in = mtu_in;
	in.mtu_out = mtu_out;
	in.bitrate_limit = limit;
	return chiaki_auto_quality_pick(&in, width, height, bitrate);
}

#define ASSERT_PICK(rtt_us, mtu_in, mtu_out, limit, w_in, h_in, b_in, changed, w_out, h_out, b_out) do { \
	unsigned int w = w_in, h = h_in, b = b_in; \
	munit_assert(pick(rtt_us, mtu_in, mtu_out, limit, &w, &h, &b) == changed); \
	munit_assert_uint(w, ==, w_out); \
	munit_assert_uint(h, ==, h_out); \
	munit_assert_uint(b, ==, b_out); \
} while(0)

static MunitResult test_auto_quality_pick(const MunitParameter params[], void *user)
{
	// A healthy local network leaves everything as wanted, however much that is
	ASSERT_PICK(800, 1454, 1454, 0, 1920, 1080, 15000, false, 1920, 1080, 15000);
	ASSERT_PICK(5000, 1454, 1454, 0, 1920, 1080, 50000, false, 1920, 1080, 50000);
	ASSERT_PICK(19999, 1400, 1300, 0, 1280, 720, 10000, false, 1280, 720, 10000);
	// So does nothing measured at all
	ASSERT_PICK(0, 0, 0, 0, 1920, 1080, 30000, false, 1920, 1080, 30000);

	// Round trip time caps the bitrate, and the resolution follows it down
	ASSERT_PICK(20000, 1454, 1454, 0, 1920, 1080, 30000, true, 1920, 1080, 15000);
	ASSERT_PICK(40000, 1454, 1454, 0, 1920, 1080, 30000, true, 1920, 1080, 10000);
	ASSERT_PICK(80000, 1454, 1454, 0, 1920, 1080, 15000, true, 1280, 720, 6000);
	// ... but only caps: asking for less than the cap changes nothing
	ASSERT_PICK(40000, 1454, 1454, 0, 1280, 720, 8000, false, 1280, 720, 8000);
	ASSERT_PICK(200000, 1454, 1454, 0, 960, 540, 6000, false, 960, 540, 6000);

	// A small MTU in either direction means a tunnel
	ASSERT_PICK(1000, 1280, 1454, 0, 1920, 1080, 30000, true, 1920, 1080, 15000);
	ASSERT_PICK(1000, 1454, 1015, 0, 1920, 1080, 30000, true, 1920, 1080, 10000);
	ASSERT_PICK(1000, 1280, 1015, 0, 1920, 1080, 8000, false, 1920, 1080, 8000);

	// A remembered limit wins when it is the lowest
	ASSERT_PICK(1000, 1454, 1454, 11250, 1920, 1080, 15000, true, 1920, 1080, 11250);
	ASSERT_PICK(1000, 1454, 1454, 8000, 1920, 1080, 15000, true, 1280, 720, 8000);
	ASSERT_PICK(1000, 1454, 1454, 4000, 1920, 1080, 15000, true, 960, 540, 4000);
	ASSERT_PICK(1000, 1454, 1454, 2500, 1920, 1080, 15000, true, 640, 360, 2500);
	ASSERT_PICK(90000, 1454, 1454, 20000, 1920, 1080, 15000, true, 1280, 720, 6000);
	// ... and never goes below what 360p needs
	ASSERT_PICK(1000, 1454, 1454, 500, 1280, 720, 10000, true, 640, 360, 2000);
	// ... nor above what was wanted
	ASSERT_PICK(1000, 1454, 1454, 500, 640, 360, 1000, false, 640, 360, 1000);

	// A resolution wanted at a low bitrate is left alone unless the bitrate is cut
	ASSERT_PICK(1000, 1454, 1454, 0, 1920, 1080, 5000, false, 1920, 1080, 5000);
	ASSERT_PICK(1000, 1454, 1454, 4000, 1920, 1080, 5000, true, 960, 540, 4000);

	// The result never asks for more than came in
	for(unsigned int rtt = 0; rtt < 200000; rtt += 7000)
	{
		for(unsigned int limit = 0; limit < 40000; limit += 1500)
		{
			unsigned int w = 1280, h = 720, b = 10000;
			pick(rtt, 1454, 1200, limit, &w, &h, &b);
			munit_assert_uint(h, <=, 720);
			munit_assert_uint(b, <=, 10000);
			munit_assert_uint(b, >=, CHIAKI_NETQUALITY_BITRATE_MIN);
		}
	}

	return MUNIT_OK;
}

static MunitResult test_auto_quality_learn(const MunitParameter params[], void *user)
{
	const uint64_t minute = 60000;

	// Short sessions say nothing
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 59000, 59000), ==, 0);
	munit_assert_uint32(chiaki_auto_quality_learn(9000, 9000, 15000, 30000, 0), ==, 9000);

	// Sustained loss for a tenth of the session, or a minute of it, lowers the limit
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 10 * minute, minute), ==, 11250);
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 120 * minute, minute), ==, 11250);
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 2 * minute, 12000), ==, 11250);
	munit_assert_uint32(chiaki_auto_quality_learn(11250, 11250, 15000, 10 * minute, 5 * minute), ==, 8437);
	// ... not below the minimum, and never up
	munit_assert_uint32(chiaki_auto_quality_learn(2000, 2000, 15000, 10 * minute, 5 * minute), ==, 2000);
	munit_assert_uint32(chiaki_auto_quality_learn(5000, 15000, 15000, 10 * minute, 5 * minute), ==, 5000);

	// A little loss changes nothing
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 10 * minute, 20000), ==, 0);
	munit_assert_uint32(chiaki_auto_quality_learn(9000, 9000, 15000, 10 * minute, 20000), ==, 9000);

	// Five clean minutes raise a limit step by step until it is gone
	munit_assert_uint32(chiaki_auto_quality_learn(8000, 8000, 15000, 4 * minute, 0), ==, 8000);
	munit_assert_uint32(chiaki_auto_quality_learn(8000, 8000, 15000, 5 * minute, 0), ==, 10000);
	munit_assert_uint32(chiaki_auto_quality_learn(10000, 10000, 15000, 5 * minute, 0), ==, 12500);
	munit_assert_uint32(chiaki_auto_quality_learn(12500, 12500, 15000, 5 * minute, 0), ==, 0);
	munit_assert_uint32(chiaki_auto_quality_learn(0, 15000, 15000, 50 * minute, 0), ==, 0);

	return MUNIT_OK;
}

static MunitResult test_loss_monitor(const MunitParameter params[], void *user)
{
	ChiakiLossMonitor m;
	chiaki_loss_monitor_init(&m);

	// A clean stream
	for(int i = 0; i < 100; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 500, 0));

	// A burst, however bad, is not sustained loss
	for(int i = 0; i < CHIAKI_LOSS_MONITOR_ENTER - 1; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 100, 400));
	for(int i = 0; i < 100; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 500, 0));

	// Loss below the threshold never is, nor are intervals without any packets
	for(int i = 0; i < 100; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 990, 10));
	for(int i = 0; i < 100; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 0, 0));
	munit_assert_uint64(m.degraded_count, ==, 0);

	// Every other interval bad: sustained once 8 of the last 15 were
	int entered_at = -1;
	for(int i = 0; i < 30 && entered_at < 0; i++)
	{
		if(chiaki_loss_monitor_push(&m, 490, (i % 2 == 0) ? 10 : 0))
			entered_at = i;
	}
	munit_assert_int(entered_at, ==, 14);
	munit_assert_uint64(m.degraded_count, ==, 1);

	// It stays so through good spells shorter than 10 s
	for(int round = 0; round < 3; round++)
	{
		for(int i = 0; i < CHIAKI_LOSS_MONITOR_LEAVE - 1; i++)
			munit_assert(chiaki_loss_monitor_push(&m, 500, 0));
		munit_assert(chiaki_loss_monitor_push(&m, 450, 50));
	}
	munit_assert_uint64(m.degraded_count, ==, 1);

	// ... and ends after one that long
	for(int i = 0; i < CHIAKI_LOSS_MONITOR_LEAVE - 1; i++)
		munit_assert(chiaki_loss_monitor_push(&m, 500, 0));
	munit_assert(!chiaki_loss_monitor_push(&m, 500, 0));
	munit_assert(!m.degraded);

	// The time spent in it is counted
	munit_assert_uint64(m.degraded_intervals, ==, 1 + 3 * CHIAKI_LOSS_MONITOR_LEAVE + CHIAKI_LOSS_MONITOR_LEAVE - 1);

	// Solid loss sets in after 8 intervals, 1.6 s
	chiaki_loss_monitor_init(&m);
	for(int i = 0; i < CHIAKI_LOSS_MONITOR_ENTER - 1; i++)
		munit_assert(!chiaki_loss_monitor_push(&m, 450, 50));
	munit_assert(chiaki_loss_monitor_push(&m, 450, 50));

	return MUNIT_OK;
}

static MunitResult test_local(const MunitParameter params[], void *user)
{
	const uint8_t lan[] = { 10, 11, 12, 37 };
	const uint8_t lan2[] = { 192, 168, 1, 5 };
	const uint8_t lan3[] = { 172, 31, 0, 1 };
	const uint8_t not_lan3[] = { 172, 32, 0, 1 };
	const uint8_t cgnat[] = { 100, 100, 1, 2 };
	const uint8_t pub[] = { 8, 8, 8, 8 };
	const uint8_t ula[16] = { 0xfd, 0x12 };
	const uint8_t linklocal[16] = { 0xfe, 0x80 };
	const uint8_t global6[16] = { 0x20, 0x01, 0x0d, 0xb8 };
	const uint8_t mapped[16] = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xff, 192, 168, 1, 5 };
	munit_assert(chiaki_netquality_addr_is_local(lan, 4));
	munit_assert(chiaki_netquality_addr_is_local(lan2, 4));
	munit_assert(chiaki_netquality_addr_is_local(lan3, 4));
	munit_assert(!chiaki_netquality_addr_is_local(not_lan3, 4));
	munit_assert(!chiaki_netquality_addr_is_local(cgnat, 4));
	munit_assert(!chiaki_netquality_addr_is_local(pub, 4));
	munit_assert(chiaki_netquality_addr_is_local(ula, 16));
	munit_assert(chiaki_netquality_addr_is_local(linklocal, 16));
	munit_assert(!chiaki_netquality_addr_is_local(global6, 16));
	munit_assert(chiaki_netquality_addr_is_local(mapped, 16));
	munit_assert(!chiaki_netquality_addr_is_local(lan, 3));

	// What a wired or wireless local network measures
	munit_assert(!chiaki_netquality_local_path_suspicious(700, 1454, 1454));
	munit_assert(!chiaki_netquality_local_path_suspicious(12000, 1454, 1454));
	// Through a VPN that has a route for the local network
	munit_assert(chiaki_netquality_local_path_suspicious(2000, 1280, 1015));
	munit_assert(chiaki_netquality_local_path_suspicious(2000, 1454, 1380));
	munit_assert(chiaki_netquality_local_path_suspicious(45000, 1454, 1454));

	return MUNIT_OK;
}

MunitTest tests_netquality[] = {
	{
		"/auto_quality_pick",
		test_auto_quality_pick,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{
		"/auto_quality_learn",
		test_auto_quality_learn,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{
		"/loss_monitor",
		test_loss_monitor,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{
		"/local",
		test_local,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{ NULL, NULL, NULL, NULL, MUNIT_TEST_OPTION_NONE, NULL }
};
