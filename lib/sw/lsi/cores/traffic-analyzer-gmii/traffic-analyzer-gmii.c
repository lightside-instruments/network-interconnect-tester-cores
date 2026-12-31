#include <stdio.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdint.h>
#include <inttypes.h>
#include <string.h>
#include <time.h>
#include <assert.h>
#include <asm/errno.h>
#include <getopt.h>

#include "devmem-map.h"
#include "ioreg.h"

#include "yang-date-and-time.h"

#define REG_ID_ADDR      0x00
#define REG_VERSION_ADDR 0x04
#define REG_FLIP_ADDR	 0x0C
#define REG_CONTROL_ADDR 0x10
#define REG_PKTS_ADDR	 0x20
#define REG_OCTETS_ADDR	 0x28
#define REG_OCTETS_IDLE_ADDR	0x30
#define REG_TIMESTAMP_SEC_ADDR	0x38
#define REG_TIMESTAMP_NSEC_ADDR	0x40
#define REG_FRAME_SIZE_ADDR	0x44
#define REG_FRAME_BUF_ADDR	0x50
#define REG_BAD_CRC_PKTS_ADDR   0x58
#define REG_BAD_CRC_OCTETS_ADDR 0x60
#define REG_BAD_PREAMBLE_PKTS_ADDR   0x68
#define REG_BAD_PREAMBLE_OCTETS_ADDR 0x70
#define REG_OCTETS_TOTAL_ADDR 0x78
#define REG_TESTFRAME_PKTS_ADDR 0x80
#define REG_SEQUENCE_ERRORS_ADDR 0x88
#define REG_LATENCY_MIN_SEC_ADDR 0x90
#define REG_LATENCY_MIN_NSEC_ADDR 0x98
#define REG_LATENCY_MAX_SEC_ADDR 0xA0
#define REG_LATENCY_MAX_NSEC_ADDR 0xA8
#define REG_LATENCY_SEC_ADDR 0xB0
#define REG_LATENCY_NSEC_ADDR 0xB8
#define REG_LAST_SEQUENCE_ERROR_EXPECTED_ADDR 0xC0
#define REG_LAST_SEQUENCE_ERROR_RECEIVED_ADDR 0xC8
#define REG_LAST_SEQUENCE_ERROR_TIMESTAMP_SEC_ADDR	0xD0
#define REG_LAST_SEQUENCE_ERROR_TIMESTAMP_NSEC_ADDR	0xD8

static struct option const long_options[] =
{
    {"interface-name", required_argument, NULL, 'i'},
    {"capture", no_argument, NULL, 'c'},
    {"verbose", no_argument, NULL, 'v'},
    {NULL, 0, NULL, 0}
};

int main(int argc, char** argv)
{
    int ret;
    unsigned int i;
    char* interface_name;
    int verbose=0;
    int capture=0;
    int optc;
    unsigned int core_index;
    char ioreg_init_arg[64];
    int ioreg_id;
    uint32_t lsb;
    uint32_t msb;
    uint64_t pkts;
    uint64_t octets;
    uint64_t octets_idle;
    uint64_t bad_crc_pkts;
    uint64_t bad_preamble_pkts;
    uint32_t frame_size;
    uint32_t frame_data;
    uint64_t testframe_pkts;
    uint64_t sequence_errors;
    uint64_t latency_min_sec;
    uint32_t latency_min_nsec;
    uint64_t latency_max_sec;
    uint32_t latency_max_nsec;
    uint64_t latency_sec;
    uint32_t latency_nsec;
    uint64_t timestamp_sec;
    uint32_t timestamp_nsec;
    uint64_t last_sequence_error_expected;
    uint64_t last_sequence_error_received;
    uint64_t last_sequence_error_timestamp_sec;
    uint32_t last_sequence_error_timestamp_nsec;
    char last_sequence_error[256]="<last-sequence-error><expected>123456789</expected><received>123456789</received><timestamp>1970-01-01T12:34:56.999999999Z</timestamp></last-sequence-error>";

    while ((optc = getopt_long (argc, argv, "i:cv", long_options, NULL)) != -1) {
        switch (optc) {
            case 'i':
                interface_name=optarg;
                break;
            case 'c':
                capture=1;
                break;
            case 'v':
                verbose=1;
                break;
            default:
                exit (-1);
        }
    }

    sscanf(interface_name, "eth%u",&core_index);

    sprintf(ioreg_init_arg, "traffic_analyzer_gmii %u", core_index);

    ioreg_id = ioreg_init(ioreg_init_arg);
    assert(ioreg_id>=0);

    ioreg_write(ioreg_id, REG_CONTROL_ADDR, 0x0); /* start */
    usleep(1000);
    ioreg_write(ioreg_id, REG_CONTROL_ADDR, 0x1); /* start */

#ifdef SIMULATION
     ioreg_close(ioreg_id);
#endif

    while(1) {
        ret = getc(stdin);
        if(ret==EOF) {
            exit(0);
        }
#ifdef SIMULATION
        ioreg_id = ioreg_init(ioreg_init_arg);
        assert(ioreg_id>=0);
#endif
        ioreg_write(ioreg_id, REG_CONTROL_ADDR, 0x2|0x1); /* freeze status registers without stopping */
        ioreg_read(ioreg_id, REG_PKTS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_PKTS_ADDR+4, &lsb);
        pkts = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_OCTETS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_OCTETS_ADDR+4, &lsb);
        octets = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_OCTETS_IDLE_ADDR, &msb);
        ioreg_read(ioreg_id, REG_OCTETS_IDLE_ADDR+4, &lsb);
        octets_idle = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_BAD_CRC_PKTS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_BAD_CRC_PKTS_ADDR+4, &lsb);
        bad_crc_pkts = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_BAD_PREAMBLE_PKTS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_BAD_PREAMBLE_PKTS_ADDR+4, &lsb);
        bad_preamble_pkts = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_TESTFRAME_PKTS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_TESTFRAME_PKTS_ADDR+4, &lsb);
        testframe_pkts = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_SEQUENCE_ERRORS_ADDR, &msb);
        ioreg_read(ioreg_id, REG_SEQUENCE_ERRORS_ADDR+4, &lsb);
        sequence_errors = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_LATENCY_MIN_SEC_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LATENCY_MIN_SEC_ADDR+4, &lsb);
        latency_min_sec = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_LATENCY_MIN_NSEC_ADDR, &latency_min_nsec);
        ioreg_read(ioreg_id, REG_LATENCY_MAX_SEC_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LATENCY_MAX_SEC_ADDR+4, &lsb);
        latency_max_sec = (uint64_t)msb<<32 | lsb;
        ioreg_read(ioreg_id, REG_LATENCY_MAX_NSEC_ADDR, &latency_max_nsec);

        ioreg_read(ioreg_id, REG_LATENCY_NSEC_ADDR, &latency_nsec);
        ioreg_read(ioreg_id, REG_LATENCY_SEC_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LATENCY_SEC_ADDR+4, &lsb);
        latency_sec = (uint64_t)msb<<32 | lsb;

        ioreg_read(ioreg_id, REG_TIMESTAMP_NSEC_ADDR, &timestamp_nsec);
        ioreg_read(ioreg_id, REG_TIMESTAMP_SEC_ADDR, &msb);
        ioreg_read(ioreg_id, REG_TIMESTAMP_SEC_ADDR+4, &lsb);
        timestamp_sec = (uint64_t)msb<<32 | lsb;

        ioreg_read(ioreg_id, REG_FRAME_SIZE_ADDR, &frame_size);

        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_EXPECTED_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_EXPECTED_ADDR+4, &lsb);
        last_sequence_error_expected = (uint64_t)msb<<32 | lsb;

        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_RECEIVED_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_RECEIVED_ADDR+4, &lsb);
        last_sequence_error_received = (uint64_t)msb<<32 | lsb;

        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_TIMESTAMP_NSEC_ADDR, &last_sequence_error_timestamp_nsec);
        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_TIMESTAMP_SEC_ADDR, &msb);
        ioreg_read(ioreg_id, REG_LAST_SEQUENCE_ERROR_TIMESTAMP_SEC_ADDR+4, &lsb);
        last_sequence_error_timestamp_sec = (uint64_t)msb<<32 | lsb;

        if(sequence_errors!=0) {
            char date_and_time_str[] = "2024-11-05T12:34:56.000000000Z+";
            ieee_1588_to_yang_date_and_time(last_sequence_error_timestamp_sec, last_sequence_error_timestamp_nsec, date_and_time_str);
            sprintf(last_sequence_error,"<last-sequence-error><timestamp>%s</timestamp><expected>%" PRIu64 "</expected><received>%" PRIu64 "</received></last-sequence-error>",date_and_time_str, last_sequence_error_expected, last_sequence_error_received);
        } else {
            last_sequence_error[0] = '\0';
        }

        printf("<state xmlns=\"urn:ietf:params:xml:ns:yang:ietf-traffic-analyzer\">"
               "<statistics><pkts>%" PRIu64 "</pkts><octets>%" PRIu64 "</octets>"
               "<idle-octets>%" PRIu64 "</idle-octets><errors>%" PRIu64 "</errors></statistics>"
               "<testframe-statistics><pkts>%" PRIu64 "</pkts><sequence-errors>%" PRIu64 "</sequence-errors>",
               pkts, octets, octets_idle, bad_crc_pkts + bad_preamble_pkts,
               testframe_pkts, sequence_errors);
        printf("<latency><samples>%" PRIu64 "</samples>", testframe_pkts);
        if (testframe_pkts) {
            printf("<min>%" PRIu64 "</min><max>%" PRIu64 "</max><latest>%" PRIu64 "</latest>",
                   latency_min_sec * UINT64_C(1000000000) + latency_min_nsec,
                   latency_max_sec * UINT64_C(1000000000) + latency_max_nsec,
                   latency_sec * UINT64_C(1000000000) + latency_nsec);
        }
        printf("</latency>%s</testframe-statistics>", last_sequence_error);

        if (capture && pkts && frame_size) {
            static const char base64[] =
                "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
            char timestamp[40];
            unsigned int bits = 0, encoded = 0;
            uint32_t accumulator = 0;
            uint32_t capture_size = frame_size < 2048 ? frame_size : 2048;

            ieee_1588_to_yang_date_and_time(timestamp_sec, timestamp_nsec, timestamp);
            printf("<capture><frames><frame><sequence-number>%" PRIu64 "</sequence-number>"
                   "<timestamp>%s</timestamp><size>%u</size><data>", pkts, timestamp, frame_size);
            for (i = 0; i < capture_size; i++) {
                if (i % 4 == 0) {
                    ioreg_read(ioreg_id, REG_FRAME_BUF_ADDR, &frame_data);
                }
                accumulator = (accumulator << 8) | ((frame_data >> (24 - 8 * (i % 4))) & 0xff);
                bits += 8;
                while (bits >= 6) {
                    bits -= 6;
                    putchar(base64[(accumulator >> bits) & 63]);
                    encoded++;
                }
            }
            if (bits) {
                putchar(base64[(accumulator << (6 - bits)) & 63]);
                encoded++;
            }
            while (encoded++ % 4) {
                putchar('=');
            }
            printf("</data></frame></frames></capture>");
        }
        printf("</state>\n");

        fflush(stdout);
        ioreg_write(ioreg_id, REG_CONTROL_ADDR, 0x1); /* unfreeze status registers */

#ifdef SIMULATION
        ioreg_close(ioreg_id);
#endif

    }
}
