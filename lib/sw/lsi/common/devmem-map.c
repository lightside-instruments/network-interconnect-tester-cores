#include <errno.h>

#include "devmem-map.h"

void *devmem_map(off_t offset, size_t len)
{
    int fd = open("/dev/mem", O_RDWR | O_SYNC);
    if (fd < 0)
        return MAP_FAILED;

    void *mapping = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, offset);
    int error = errno;
    close(fd);
    errno = error;
    return mapping;
}
