#include <arpa/inet.h>
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "devmem-map.h"
#include "ioreg.h"

#define REGISTER_WINDOW (16 * 1024)
#define MAX_REGISTER_OFFSETS 128

struct register_offset {
    uint32_t logical;
    uint32_t physical;
};

static void *mapping = MAP_FAILED;
static size_t mapping_length;
static volatile uint32_t *registers;
static struct register_offset offsets[MAX_REGISTER_OFFSETS];
static size_t offset_count;
static size_t register_length;

static int find_core_node(const char *arg, char *node, size_t capacity)
{
    char core[64], index[11], extra, command[128];
    if (!arg || sscanf(arg, "%63[a-zA-Z0-9_-] %10[0-9] %c",
                       core, index, &extra) != 2) {
        errno = EINVAL;
        return -1;
    }

    snprintf(command, sizeof(command), "get-core-offset --node %s %s", core, index);
    FILE *output = popen(command, "r");
    if (!output)
        return -1;

    char *line = fgets(node, capacity, output);
    int status = pclose(output);
    if (!line || status != 0) {
        errno = ENOENT;
        return -1;
    }
    char *newline = strchr(node, '\n');
    if (!newline) {
        errno = ENAMETOOLONG;
        return -1;
    }
    *newline = '\0';
    return 0;
}

/* Device Tree cells hold legacy byte offsets and the corresponding byte
 * offsets within the actual core. A legacy node has no translation. */
static int load_register_offsets(const char *node)
{
    char path[PATH_MAX];
    if (snprintf(path, sizeof(path), "%s/lsi,register-offsets", node) >= (int)sizeof(path)) {
        errno = ENAMETOOLONG;
        return -1;
    }

    offset_count = 0;
    register_length = REGISTER_WINDOW;
    FILE *property = fopen(path, "rb");
    if (!property)
        return errno == ENOENT ? 0 : -1;

    register_length = 0;
    uint32_t pair[2];
    size_t count;
    while ((count = fread(pair, 1, sizeof(pair), property)) == sizeof(pair)) {
        uint32_t logical = ntohl(pair[0]);
        uint32_t physical = ntohl(pair[1]);
        if (offset_count >= MAX_REGISTER_OFFSETS || ((logical | physical) & 3) ||
            physical > REGISTER_WINDOW - sizeof(uint32_t)) {
            fclose(property);
            errno = EINVAL;
            return -1;
        }
        offsets[offset_count++] = (struct register_offset){ logical, physical };
        if (physical + sizeof(uint32_t) > register_length)
            register_length = physical + sizeof(uint32_t);
    }
    int invalid = count != 0 || ferror(property) || !offset_count;
    fclose(property);
    if (invalid) {
        errno = EINVAL;
        return -1;
    }
    return 0;
}

int ioreg_init(char *arg)
{
    char node[PATH_MAX];
    if (mapping != MAP_FAILED) {
        errno = EBUSY;
        return -1;
    }
    if (find_core_node(arg, node, sizeof(node)) < 0 || load_register_offsets(node) < 0)
        return -1;

    const char *unit_address = strrchr(node, '@');
    char *end;
    errno = 0;
    unsigned long long base = unit_address ? strtoull(unit_address + 1, &end, 16) : 0;
    if (!unit_address || end == unit_address + 1 || *end || errno || (base & 3) ||
        (off_t)base < 0 || (unsigned long long)(off_t)base != base) {
        errno = EINVAL;
        return -1;
    }

    long page_size = sysconf(_SC_PAGESIZE);
    if (page_size <= 0)
        return -1;

    size_t page_offset = base % page_size;
    mapping_length = page_offset + register_length;
    mapping = devmem_map(base - page_offset, mapping_length);
    if (mapping == MAP_FAILED)
        return -1;

    registers = (volatile uint32_t *)((char *)mapping + page_offset);
    return 0;
}

static volatile uint32_t *find_register(int instance_id, uint32_t address)
{
    if (instance_id != 0 || mapping == MAP_FAILED || (address & 3)) {
        errno = EINVAL;
        return NULL;
    }
    if (offset_count == 0 && address <= register_length - sizeof(uint32_t))
        return registers + address / sizeof(uint32_t);

    for (size_t i = 0; i < offset_count; i++) {
        if (offsets[i].logical == address)
            return registers + offsets[i].physical / sizeof(uint32_t);
    }
    errno = EINVAL;
    return NULL;
}

int ioreg_read(int instance_id, uint32_t address, uint32_t *value)
{
    volatile uint32_t *reg = find_register(instance_id, address);
    if (!reg)
        return -1;

    *value = *reg;
    usleep(1); /* Preserve the access delay required by legacy AXI targets. */
    return 0;
}

int ioreg_write(int instance_id, uint32_t address, uint32_t value)
{
    volatile uint32_t *reg = find_register(instance_id, address);
    if (!reg)
        return -1;

    *reg = value;
    usleep(1);
    return 0;
}

int ioreg_close(int instance_id)
{
    if (instance_id != 0 || mapping == MAP_FAILED) {
        errno = EINVAL;
        return -1;
    }
    if (munmap(mapping, mapping_length) < 0)
        return -1;

    mapping = MAP_FAILED;
    return 0;
}
