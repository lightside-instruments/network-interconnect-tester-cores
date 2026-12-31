
#include <stdio.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <assert.h>
#include <errno.h>
#include <ctype.h>
#include <getopt.h>

#include "devmem-map.h"
#include "ioreg.h"
#include "hexstr.h"

static struct option const long_options[] =
{
    {"disable", no_argument, NULL, 'D'},
    {"interface-name", required_argument, NULL, 'i'},
    {"frame-size", required_argument, NULL, 's'},
    {"frame-data", required_argument, NULL, 'd'},
    {"interframe-gap", required_argument, NULL, 'f'},
    {"gap", required_argument, NULL, 'f'},
    {"interburst-gap", required_argument, NULL, 'b'},
    {"burst-gap", required_argument, NULL, 'b'},
    {"frames-per-burst", required_argument, NULL, 'n'},
    {"bursts-per-stream", required_argument, NULL, 'p'},
    {"total-frames", required_argument, NULL, 't'},
    {"testframe-type", required_argument, NULL, 'T'},
    {"realtime-epoch", required_argument, NULL, 'e'},
    {"interface-speed", required_argument, NULL, 'S'},
    {"stdout-mode", required_argument, NULL, 'm'},
    {NULL, 0, NULL, 0}
};

void print_frame(uint64_t frame_index, uint32_t frame_size, uint8_t* frame_data, uint64_t tx_time_sec, uint32_t tx_time_nsec)
{
    int i;
    printf("%9llu %015llu:%09u %4u ", frame_index, tx_time_sec, tx_time_nsec, frame_size);
    for(i=0;i<frame_size;i++) {
        printf("%02X",frame_data[i]);
    }
    printf("\n");
}

#define REG_CONTROL_ADDR 0x10
#define REG_INTERFRAME_GAP_ADDR 0x14
#define REG_INTERBURST_GAP_ADDR 0x18
#define REG_FRAMES_PER_BURST_ADDR 0x1C
#define REG_TOTAL_FRAMES_ADDR  0x20
#define REG_FRAME_SIZE_ADDR 0x44
#define REG_FRAME_BUF_ADDR 0x50
#define REG_FRAME_BUF_ADDRESS_ADDR 0x54
#define PREAMBLE_SIZE 8
#define MIN_GAP_REGISTER 3
#define MAX_FRAME_SIZE (2048 - PREAMBLE_SIZE)

static uint32_t gap_register_value(uint32_t gap)
{
    /* The API includes the preamble. The RTL subtracts three more cycles. */
    if (gap < PREAMBLE_SIZE + MIN_GAP_REGISTER) {
        return MIN_GAP_REGISTER;
    }
    return gap - PREAMBLE_SIZE;
}


static int traffic_generator_common(unsigned int disable, char* interface_name, char* realtime_epoch, uint32_t frame_size, char* frame_data_hexstr, uint32_t interframe_gap, uint32_t interburst_gap, uint32_t frames_per_burst, uint32_t bursts_per_stream, uint64_t total_frames, char* testframe_type)
{
    unsigned int i;
    int ioreg_id;
    uint32_t value;
    unsigned int core_index;
    char ioreg_init_arg[64];
    uint8_t frame_data[MAX_FRAME_SIZE] = {0};
    unsigned int dynamic_len;
    size_t hex_len = strlen(frame_data_hexstr);
    size_t data_len = (hex_len + 1) / 3;

    char trailing;
    if (!interface_name || sscanf(interface_name, "eth%u%c", &core_index, &trailing) != 1) {
        fprintf(stderr, "Invalid GMII generator interface\n");
        return 1;
    }

    printf("Core index: %u\n", core_index);

    sprintf(ioreg_init_arg, "traffic_generator_gmii %u", core_index);

    ioreg_id = ioreg_init(ioreg_init_arg);
    assert(ioreg_id>=0);

    if(disable) {
        ioreg_write(ioreg_id, 0x10, 0x0); /* disable generator */
        return 0;
    }

    ioreg_read(ioreg_id, 0x0000, &value);
    printf("Read IP id: %08X\n", value);

    if(testframe_type!=NULL && 0!=strcmp(testframe_type,"static")) {
        dynamic_len = 8+10+4; // sequence num(8), timestamp(10), crc(4)
    } else {
        dynamic_len = 0;
    }

    if (frame_size < dynamic_len || frame_size > MAX_FRAME_SIZE ||
        data_len > frame_size || (hex_len && hex_len % 3 != 2)) {
        fprintf(stderr, "Invalid GMII frame size or payload length\n");
        return 1;
    }
    for (i = 0; i < hex_len; i++) {
        if (i % 3 == 2 ? frame_data_hexstr[i] != ':' :
                         !isxdigit((unsigned char)frame_data_hexstr[i])) {
            fprintf(stderr, "Invalid GMII frame data\n");
            return 1;
        }
    }

    for (i = 0; i < data_len; i++) {
        frame_data[i] = (hexchar2byte(frame_data_hexstr[3*i]) << 4) |
                        hexchar2byte(frame_data_hexstr[3*i+1]);
    }

    ioreg_write(ioreg_id, REG_INTERFRAME_GAP_ADDR, gap_register_value(interframe_gap));
    ioreg_write(ioreg_id, REG_INTERBURST_GAP_ADDR, gap_register_value(interburst_gap));
    ioreg_write(ioreg_id, REG_FRAMES_PER_BURST_ADDR, frames_per_burst);
    ioreg_write(ioreg_id, REG_FRAME_SIZE_ADDR, frame_size+PREAMBLE_SIZE-dynamic_len);

    /* Ethernet Layer 1 Preamble 8 octets */
    ioreg_write(ioreg_id, REG_FRAME_BUF_ADDRESS_ADDR, 0);
    ioreg_write(ioreg_id, REG_FRAME_BUF_ADDR, 0x55555555);
    ioreg_write(ioreg_id, REG_FRAME_BUF_ADDRESS_ADDR, 1);
    ioreg_write(ioreg_id, REG_FRAME_BUF_ADDR, 0x555555d5);

    frame_size = frame_size - dynamic_len;
    for(i=0;i<frame_size;i+=4) {
        uint32_t value = 0;
        value |= ((uint32_t)frame_data[i])<<24;
        if((i+1)<frame_size) {
            value |= ((uint32_t)frame_data[i+1])<<16;
        }
        if((i+2)<frame_size) {
            value |= ((uint32_t)frame_data[i+2])<<8;
        }
        if((i+3)<frame_size) {
            value |= ((uint32_t)frame_data[i+3]);
        }
        ioreg_write(ioreg_id, REG_FRAME_BUF_ADDRESS_ADDR, 2+i/4);
        ioreg_write(ioreg_id, REG_FRAME_BUF_ADDR, value);
        printf("[%03d] %08X\n",2+i/4,value);
    }

    ioreg_write(ioreg_id, REG_TOTAL_FRAMES_ADDR, (uint32_t)(total_frames>>32));
    ioreg_write(ioreg_id, REG_TOTAL_FRAMES_ADDR+4, (uint32_t)(total_frames&0xFFFFFFFF));

    if(testframe_type!=NULL && 0!=strcmp(testframe_type,"static")) {
        value = 0x3;
    } else {
        value = 0x1;
    }
    ioreg_write(ioreg_id, 0x10, value); /* enable generator */

    printf("Write CONTROL: %08X\n", value);

    return 0;
}

static int traffic_generator_disable(char* interface_name, char* realtime_epoch, uint32_t frame_size, char* frame_data_hexstr, uint32_t interframe_gap, uint32_t interburst_gap, uint32_t frames_per_burst, uint32_t bursts_per_stream, uint64_t total_frames, char* testframe_type)
{
    printf("Stopping traffic-generator-gmii for %s\n", interface_name);
    return traffic_generator_common(1, interface_name, realtime_epoch, frame_size, frame_data_hexstr, interframe_gap, interburst_gap, frames_per_burst, bursts_per_stream, total_frames, testframe_type);
}

static int traffic_generator_init(char* interface_name, char* realtime_epoch, uint32_t frame_size, char* frame_data_hexstr, uint32_t interframe_gap, uint32_t interburst_gap, uint32_t frames_per_burst, uint32_t bursts_per_stream, uint64_t total_frames, char* testframe_type)
{
    printf("Starting traffic-generator-gmii for %s\n", interface_name);
    return traffic_generator_common(0, interface_name, realtime_epoch, frame_size, frame_data_hexstr, interframe_gap, interburst_gap, frames_per_burst, bursts_per_stream, total_frames, testframe_type);
}

int main(int argc, char** argv)
{
    int ret;
    uint64_t tx_time_sec;
    uint32_t tx_time_nsec;
    unsigned int disable = 0;
    char* interface_name = NULL;
    uint32_t frame_size=64;
    char* frame_data_hexstr="";
    uint32_t interframe_gap=20;
    uint32_t interburst_gap=0;
    uint32_t frames_per_burst=0;
    uint32_t bursts_per_stream=0;
    uint64_t total_frames=0;
    char* testframe_type=NULL;
    char* realtime_epoch=NULL;
    uint64_t interface_speed=1000000000; /* 1G */
    char* src_mac_address=NULL;
    char* dst_mac_address=NULL;
    char* src_ipv4_address=NULL;
    char* dst_ipv4_address=NULL;
    char* src_udp_port=NULL;
    char* dst_udp_port=NULL;

    int optc;
    char *end;
    unsigned long long number;
    struct timespec epoch,rel,abs,now,req,rem;

    int stdout_mode = 0;

    while ((optc = getopt_long (argc, argv, "D:i:s:d:f:b:n:p:t:T:e:S:m", long_options, NULL)) != -1) {
        switch (optc) {
            case 'D':
                disable = 1;
                break;
            case 'i':
                interface_name=optarg;
                break;
            case 's':
                errno = 0;
                number = strtoull(optarg, &end, 10);
                if (!isdigit((unsigned char)optarg[0]) || *end) {
                    fprintf(stderr, "Expected an unsigned integer for --frame-size: %s\n", optarg);
                    return 1;
                }
                if (errno == ERANGE || number > UINT32_MAX) {
                    fprintf(stderr, "Core implementation limit reached: %s\n", optarg);
                    return 1;
                }
                frame_size = (uint32_t)number;
                break;
            case 'd':
                frame_data_hexstr = optarg; /*hexstr*/
                break;
            case 'f':
                errno = 0;
                number = strtoull(optarg, &end, 10);
                if (!isdigit((unsigned char)optarg[0]) || *end) {
                    fprintf(stderr, "Expected an unsigned integer for --gap: %s\n", optarg);
                    return 1;
                }
                if (errno == ERANGE || number > UINT32_MAX) {
                    fprintf(stderr, "Core implementation limit reached: %s\n", optarg);
                    return 1;
                }
                interframe_gap = (uint32_t)number;
                break;
            case 'b':
                errno = 0;
                number = strtoull(optarg, &end, 10);
                if (!isdigit((unsigned char)optarg[0]) || *end) {
                    fprintf(stderr, "Expected an unsigned integer for --burst-gap: %s\n", optarg);
                    return 1;
                }
                if (errno == ERANGE || number > UINT32_MAX) {
                    fprintf(stderr, "Core implementation limit reached: %s\n", optarg);
                    return 1;
                }
                interburst_gap = (uint32_t)number;
                break;
            case 'n':
                errno = 0;
                number = strtoull(optarg, &end, 10);
                if (!isdigit((unsigned char)optarg[0]) || *end) {
                    fprintf(stderr, "Expected an unsigned integer for --frames-per-burst: %s\n", optarg);
                    return 1;
                }
                if (errno == ERANGE || number > UINT32_MAX) {
                    fprintf(stderr, "Core implementation limit reached: %s\n", optarg);
                    return 1;
                }
                frames_per_burst = (uint32_t)number;
                break;
            case 'p':
                bursts_per_stream = atoi(optarg);
                break;
            case 't':
                total_frames = atoll(optarg);
                break;
            case 'T':
                testframe_type = optarg;
                break;
            case 'e':
                realtime_epoch = optarg;
                break;
            case 'S':
                interface_speed = atoll(optarg);
                break;
            case 'm':
                stdout_mode = 1;
                break;
            default:
                exit (-1);
        }
    }

    setenv("TZ", "UTC", 1);
    tzset();


    if(realtime_epoch==NULL) {
        time_t sec;
        struct tm t;

        static char buf[] = "YYYY-MM-DDThh:mm:ss.nnnnnnnnnZ";

        clock_gettime( CLOCK_REALTIME/*CLOCK_MONOTONIC*/, &epoch);
        sec = epoch.tv_sec + 1; /* round up */
        assert (localtime_r(&sec, &t) != NULL);
        ret = strftime(buf, strlen(buf)+1, "%FT%T.000000000Z", &t);
        assert(ret==strlen("YYYY-MM-DDThh:mm:ss.nnnnnnnnnZ"));
        realtime_epoch = buf;
    }

    if(disable) {
        printf("disable\n");
        return traffic_generator_disable(interface_name, realtime_epoch, frame_size, frame_data_hexstr, interframe_gap, interburst_gap, frames_per_burst, bursts_per_stream, total_frames, testframe_type);
    }

    return traffic_generator_init(interface_name, realtime_epoch, frame_size, frame_data_hexstr, interframe_gap, interburst_gap, frames_per_burst, bursts_per_stream, total_frames, testframe_type);
}

