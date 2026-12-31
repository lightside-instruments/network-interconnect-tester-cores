#include <errno.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>

#include "devmem-map.h"

int main(int argc, char *argv[])
{
    if (argc != 2 && argc != 3) {
        fprintf(stderr, "Usage: devmem32 <reg-offset> [write-value]\n");
        return 1;
    }

    char *end;
    errno = 0;
    uintmax_t address = strtoumax(argv[1], &end, 16);
    if (end == argv[1] || *end || errno || (address & 3) ||
        (off_t)address < 0 || (uintmax_t)(off_t)address != address) {
        fprintf(stderr, "devmem32: invalid register address\n");
        return 1;
    }

    uintmax_t value = 0;
    if (argc == 3) {
        errno = 0;
        value = strtoumax(argv[2], &end, 16);
        if (end == argv[2] || *end || errno || value > UINT32_MAX) {
            fprintf(stderr, "devmem32: invalid register value\n");
            return 1;
        }
    }

    long page_size = sysconf(_SC_PAGESIZE);
    if (page_size <= 0)
        return 1;
    size_t page_offset = address % page_size;
    void *mapping = devmem_map(address - page_offset, page_size);
    if (mapping == MAP_FAILED) {
        perror("devmem32");
        return 1;
    }

    volatile uint32_t *reg = (volatile uint32_t *)((char *)mapping + page_offset);
    if (argc == 3)
        *reg = (uint32_t)value;
    else
        printf("0x%08" PRIx32 "\n", *reg);

    return munmap(mapping, page_size) < 0;
}
