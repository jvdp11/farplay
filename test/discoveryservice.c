// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include <munit.h>

#include <chiaki/discoveryservice.h>

#define IP(a, b, c, d) (((uint32_t)(a) << 24) | ((uint32_t)(b) << 16) | ((uint32_t)(c) << 8) | (uint32_t)(d))

static MunitResult test_sweep_range(const MunitParameter params[], void *user)
{
	uint32_t first = 0;
	uint32_t last = 0;

	// An ordinary /24 is covered whole, without network and broadcast address
	munit_assert(chiaki_discovery_service_sweep_range(IP(10, 11, 12, 34), 24, &first, &last));
	munit_assert_uint32(first, ==, IP(10, 11, 12, 1));
	munit_assert_uint32(last, ==, IP(10, 11, 12, 254));

	// A smaller network stays inside its own bounds
	munit_assert(chiaki_discovery_service_sweep_range(IP(192, 168, 1, 130), 26, &first, &last));
	munit_assert_uint32(first, ==, IP(192, 168, 1, 129));
	munit_assert_uint32(last, ==, IP(192, 168, 1, 190));

	munit_assert(chiaki_discovery_service_sweep_range(IP(192, 168, 1, 9), 30, &first, &last));
	munit_assert_uint32(first, ==, IP(192, 168, 1, 9));
	munit_assert_uint32(last, ==, IP(192, 168, 1, 10));

	// A larger one is capped to the /24 around this machine, not the one below the broadcast address
	munit_assert(chiaki_discovery_service_sweep_range(IP(10, 11, 12, 34), 16, &first, &last));
	munit_assert_uint32(first, ==, IP(10, 11, 12, 1));
	munit_assert_uint32(last, ==, IP(10, 11, 12, 254));
	munit_assert(chiaki_discovery_service_sweep_range(IP(10, 11, 12, 34), 0, &first, &last));
	munit_assert_uint32(last - first + 1, ==, 254);

	// Point-to-point links and nonsense have nobody to ask
	munit_assert(!chiaki_discovery_service_sweep_range(IP(10, 0, 0, 1), 31, &first, &last));
	munit_assert(!chiaki_discovery_service_sweep_range(IP(10, 0, 0, 1), 32, &first, &last));
	munit_assert(!chiaki_discovery_service_sweep_range(IP(10, 0, 0, 1), 99, &first, &last));
	munit_assert(!chiaki_discovery_service_sweep_range(0, 24, &first, &last));

	return MUNIT_OK;
}

static MunitResult test_sweep_delay(const MunitParameter params[], void *user)
{
	// Nothing found: back off from 10 s to five minutes (in 500 ms pings)
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(0, false, false), ==, 20);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(1, false, false), ==, 20);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(2, false, false), ==, 40);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(3, false, false), ==, 80);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(5, false, false), ==, 320);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(6, false, false), ==, 600);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(1000000, false, false), ==, 600);

	// A console is known: look for more only every five minutes
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(1, true, false), ==, 600);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(50, true, false), ==, 600);

	// Broadcasts work: every half hour, whatever else
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(1, false, true), ==, 3600);
	munit_assert_uint64(chiaki_discovery_service_sweep_delay_pings(9, true, true), ==, 3600);

	return MUNIT_OK;
}

MunitTest tests_discovery_service[] = {
	{
		"/sweep_range",
		test_sweep_range,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{
		"/sweep_delay",
		test_sweep_delay,
		NULL,
		NULL,
		MUNIT_TEST_OPTION_NONE,
		NULL
	},
	{ NULL, NULL, NULL, NULL, MUNIT_TEST_OPTION_NONE, NULL }
};
