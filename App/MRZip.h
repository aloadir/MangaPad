// Minimal read-only ZIP reader (stored + deflate, zip64). Plain C.
#ifndef MRZIP_H
#define MRZIP_H
#include <stdint.h>
#include <stddef.h>
typedef struct { char *name; uint64_t csize, usize, offset; uint16_t method, flags; } mrzip_entry;
typedef struct { int fd; size_t count; mrzip_entry *entries; } mrzip;
mrzip *mrzip_open(const char *path);
void   mrzip_close(mrzip *z);
// Returns 0 on success; *out must be free()d by the caller. Safe to call from several threads.
int    mrzip_read(const mrzip *z, size_t index, void **out, size_t *outlen);
#endif
