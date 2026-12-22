#include "MRZip.h"
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <zlib.h>
#define MAX_ENTRY (100u*1024u*1024u)
#define MAX_CDIR  (64u*1024u*1024u)
static uint16_t r16(const uint8_t *p){ return (uint16_t)(p[0] | (p[1]<<8)); }
static uint32_t r32(const uint8_t *p){ return (uint32_t)p[0] | ((uint32_t)p[1]<<8) | ((uint32_t)p[2]<<16) | ((uint32_t)p[3]<<24); }
static uint64_t r64(const uint8_t *p){ return (uint64_t)r32(p) | ((uint64_t)r32(p+4)<<32); }
static int pread_full(int fd, void *buf, size_t n, uint64_t off){
    uint8_t *p = buf;
    while(n){ ssize_t r = pread(fd, p, n, (off_t)off); if(r <= 0) return -1; p += r; n -= (size_t)r; off += (uint64_t)r; }
    return 0;
}
void mrzip_close(mrzip *z){
    if(!z) return;
    for(size_t i=0;i<z->count;i++) free(z->entries[i].name);
    free(z->entries);
    if(z->fd >= 0) close(z->fd);
    free(z);
}
mrzip *mrzip_open(const char *path){
    int fd = open(path, O_RDONLY);
    if(fd < 0) return NULL;
    struct stat st;
    uint8_t *tail = NULL, *cd = NULL; mrzip *z = NULL;
    if(fstat(fd,&st) || !S_ISREG(st.st_mode) || st.st_size < 22) goto fail;
    uint64_t fsize = (uint64_t)st.st_size;
    size_t tlen = fsize < 65557 ? (size_t)fsize : 65557;
    tail = malloc(tlen);
    if(!tail || pread_full(fd, tail, tlen, fsize - tlen)) goto fail;
    long e = -1;
    for(long i=(long)tlen-22;i>=0;i--) if(r32(tail+i)==0x06054b50){ e=i; break; }
    if(e < 0) goto fail;
    uint64_t n = r16(tail+e+10), cdsize = r32(tail+e+12), cdoff = r32(tail+e+16);
    uint64_t eocd = fsize - tlen + (uint64_t)e, cdend = eocd;
    if((n==0xFFFF || cdsize==0xFFFFFFFFu || cdoff==0xFFFFFFFFu) && e >= 20 && r32(tail+e-20)==0x07064b50){
        uint8_t h[56]; uint64_t zo = r64(tail+e-20+8);
        if(zo + 56 > fsize || pread_full(fd,h,56,zo) || r32(h)!=0x06064b50) goto fail;
        n = r64(h+32); cdsize = r64(h+40); cdoff = r64(h+48); cdend = zo;
    }
    if(cdsize > MAX_CDIR || cdsize > cdend || n > cdsize/46) goto fail;
    // Some archives have junk in front: trust the position of the directory, not its stored offset.
    uint64_t start = cdend - cdsize, delta = 0;
    if(start > cdoff) delta = start - cdoff;
    cd = malloc(cdsize ? (size_t)cdsize : 1);
    if(!cd || pread_full(fd, cd, (size_t)cdsize, start)) goto fail;
    z = calloc(1,sizeof *z); if(!z) goto fail;
    z->fd = fd;
    z->entries = calloc(n ? (size_t)n : 1, sizeof(mrzip_entry));
    if(!z->entries) goto fail;
    size_t p = 0;
    for(uint64_t i=0;i<n;i++){
        if(p + 46 > cdsize || r32(cd+p)!=0x02014b50) break;
        uint16_t nl=r16(cd+p+28), xl=r16(cd+p+30), cl=r16(cd+p+32);
        if(p + 46 + nl + xl + cl > cdsize) break;
        mrzip_entry *en = &z->entries[z->count];
        en->flags=r16(cd+p+8); en->method=r16(cd+p+10);
        en->csize=r32(cd+p+20); en->usize=r32(cd+p+24); en->offset=r32(cd+p+42);
        const uint8_t *x = cd+p+46+nl; size_t xp=0;
        while(xp + 4 <= xl){
            uint16_t id=r16(x+xp), sz=r16(x+xp+2);
            if(xp + 4 + sz > xl) break;
            if(id==1){
                const uint8_t *q=x+xp+4, *qe=q+sz;
                if(en->usize==0xFFFFFFFFu && q+8<=qe){ en->usize=r64(q); q+=8; }
                if(en->csize==0xFFFFFFFFu && q+8<=qe){ en->csize=r64(q); q+=8; }
                if(en->offset==0xFFFFFFFFu && q+8<=qe){ en->offset=r64(q); }
            }
            xp += 4u + sz;
        }
        en->offset += delta;
        en->name = malloc((size_t)nl+1);
        if(!en->name) goto fail;
        memcpy(en->name, cd+p+46, nl); en->name[nl]=0;
        z->count++;
        p += 46u + nl + xl + cl;
    }
    free(tail); free(cd);
    return z;
fail:
    free(tail); free(cd);
    if(z){ z->fd = -1; mrzip_close(z); }
    close(fd);
    return NULL;
}
int mrzip_read(const mrzip *z, size_t index, void **out, size_t *outlen){
    if(!z || index >= z->count) return -1;
    const mrzip_entry *e = &z->entries[index];
    if((e->flags & 1) || (e->method!=0 && e->method!=8)) return -2;         // encrypted / unknown method
    if(e->usize==0 || e->usize > MAX_ENTRY || e->csize > MAX_ENTRY) return -3;
    uint8_t h[30];
    if(pread_full(z->fd,h,30,e->offset) || r32(h)!=0x04034b50) return -4;
    uint64_t data = e->offset + 30 + r16(h+26) + r16(h+28);
    if(e->method==0 && e->csize != e->usize) return -4;
    uint8_t *c = malloc(e->csize ? (size_t)e->csize : 1); if(!c) return -5;
    if(pread_full(z->fd,c,(size_t)e->csize,data)){ free(c); return -4; }
    if(e->method==0){ *out=c; *outlen=(size_t)e->usize; return 0; }
    uint8_t *u = malloc((size_t)e->usize); if(!u){ free(c); return -5; }
    z_stream s; memset(&s,0,sizeof s);
    s.next_in=c; s.avail_in=(uInt)e->csize; s.next_out=u; s.avail_out=(uInt)e->usize;
    int r = inflateInit2(&s,-15);
    if(r==Z_OK){ r = inflate(&s,Z_FINISH); inflateEnd(&s); }
    free(c);
    if(r!=Z_STREAM_END || s.total_out!=e->usize){ free(u); return -6; }
    *out=u; *outlen=(size_t)e->usize; return 0;
}
