#import "MRServer.h"
#import "MRStore.h"
#include "MRZip.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <sys/time.h>
#include <poll.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <limits.h>
#include <errno.h>
#include <string.h>
#include <strings.h>
#define MAX_HEAD 16384
#define CHUNK 65536
#define RESERVE (30ull*1024*1024)          // never fill the iPad completely
static BOOL sendAll(int fd,const void *b,size_t n){
    const char *p=b; while(n){
#ifdef MSG_NOSIGNAL
        ssize_t r=send(fd,p,n,MSG_NOSIGNAL);
#else
        ssize_t r=send(fd,p,n,0);
#endif
        if(r<0&&errno==EINTR) continue; if(r<=0) return NO; p+=r; n-=(size_t)r; } return YES;
}
static void reply(int fd,int code,NSString *type,NSData *body){
    const char *w=code==200?"OK":code==404?"Not Found":code==409?"Conflict":code==403?"Forbidden":"Error";
    NSString *h=[NSString stringWithFormat:@"HTTP/1.1 %d %s\r\nContent-Type: %@\r\nContent-Length: %lu\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\n\r\n",code,w,type,(unsigned long)body.length];
    NSData *d=[h dataUsingEncoding:NSUTF8StringEncoding]; if(sendAll(fd,d.bytes,d.length)) sendAll(fd,body.bytes,body.length);
}
static void json(int fd,int code,id o){ reply(fd,code,@"application/json; charset=utf-8",[NSJSONSerialization dataWithJSONObject:o options:0 error:NULL]); }
static void fail(int fd,int code,NSString *why,NSString *msg){ json(fd,code,@{@"error":why,@"message":msg}); }
static NSString *unpct(NSString *s){ return [[s stringByReplacingOccurrencesOfString:@"+" withString:@" "] stringByRemovingPercentEncoding]; }

@interface MRServer(){ int _lfd,_wake[2]; dispatch_semaphore_t _ended; NSMutableSet *_conns; NSLock *_lock; }
@end
@implementation MRServer
+ (MRServer *)shared{ static MRServer *s; static dispatch_once_t o; dispatch_once(&o,^{ s=[MRServer new]; }); return s; }
- (instancetype)init{ if((self=[super init])){ _conns=[NSMutableSet set]; _lock=[NSLock new]; _lfd=-1; } return self; }
+ (NSString *)wifiAddress{
    struct ifaddrs *a=NULL,*i; NSString *r=nil; if(getifaddrs(&a)) return nil;
    for(i=a;i;i=i->ifa_next) if(i->ifa_addr&&i->ifa_addr->sa_family==AF_INET&&(i->ifa_flags&IFF_UP)&&!strncmp(i->ifa_name,"en",2)){ char b[INET_ADDRSTRLEN]; struct in_addr ip=((struct sockaddr_in *)(void *)i->ifa_addr)->sin_addr; if((ntohl(ip.s_addr)>>16)==0xA9FE) continue; if(inet_ntop(AF_INET,&ip,b,sizeof b)){ r=@(b); break; } }
    freeifaddrs(a); return r;
}
+ (unsigned long long)freeSpace{ return [[[NSFileManager defaultManager] attributesOfFileSystemForPath:MRMangaDir() error:NULL][NSFileSystemFreeSize] unsignedLongLongValue]; }
- (BOOL)start{
    if(_running) return YES;
    NSFileManager *fm=[NSFileManager defaultManager]; for(NSString *n in [fm contentsOfDirectoryAtPath:MRBaseDir() error:NULL]) if([n hasPrefix:@".upload-"]) [fm removeItemAtPath:[MRBaseDir() stringByAppendingPathComponent:n] error:NULL];
    for(int p=8080;p<8090;p++){
        int fd=socket(AF_INET,SOCK_STREAM,0); if(fd<0) return NO; int on=1; setsockopt(fd,SOL_SOCKET,SO_REUSEADDR,&on,sizeof on);
        struct sockaddr_in s; memset(&s,0,sizeof s); s.sin_family=AF_INET; s.sin_port=htons((uint16_t)p); s.sin_addr.s_addr=htonl(INADDR_ANY);
        if(bind(fd,(struct sockaddr *)&s,sizeof s)||listen(fd,16)){ close(fd); continue; }
        if(pipe(_wake)){ close(fd); return NO; } fcntl(fd,F_SETFL,fcntl(fd,F_GETFL,0)|O_NONBLOCK);
        _lfd=fd; _port=p; _running=YES; _ended=dispatch_semaphore_create(0);
        NSThread *t=[[NSThread alloc] initWithTarget:self selector:@selector(loop) object:nil]; t.name=@"mangapad.server"; [t start]; return YES;
    }
    return NO;
}
- (void)stop{
    if(!_running) return; _running=NO; if(write(_wake[1],"x",1)<0){} dispatch_semaphore_wait(_ended,DISPATCH_TIME_FOREVER);
    close(_wake[0]); close(_wake[1]); [_lock lock]; for(NSNumber *n in _conns) shutdown(n.intValue,SHUT_RDWR); [_lock unlock];
}
- (void)loop{
    for(;;) @autoreleasepool{
        struct pollfd p[2]={{_lfd,POLLIN,0},{_wake[0],POLLIN,0}}; if(poll(p,2,-1)<0&&errno!=EINTR) break; if(p[1].revents) break; if(!(p[0].revents&POLLIN)) continue;
        int c=accept(_lfd,NULL,NULL); if(c<0) continue; fcntl(c,F_SETFL,fcntl(c,F_GETFL,0)&~O_NONBLOCK);
#ifdef SO_NOSIGPIPE
        int on=1; setsockopt(c,SOL_SOCKET,SO_NOSIGPIPE,&on,sizeof on);
#endif
        struct timeval tv={45,0}; setsockopt(c,SOL_SOCKET,SO_RCVTIMEO,&tv,sizeof tv); setsockopt(c,SOL_SOCKET,SO_SNDTIMEO,&tv,sizeof tv);
        [_lock lock]; BOOL full=_conns.count>=12; if(!full) [_conns addObject:@(c)]; [_lock unlock]; if(full){ close(c); continue; }
        NSThread *t=[[NSThread alloc] initWithTarget:self selector:@selector(serve:) object:@(c)]; t.stackSize=512*1024; [t start];
    }
    close(_lfd); _lfd=-1; dispatch_semaphore_signal(_ended);
}
- (void)serve:(NSNumber *)n{ @autoreleasepool{
    int fd=n.intValue; unsigned long long left=0; [self handle:fd left:&left];
    // Read what the browser is still sending, or it would see a dropped connection instead of our answer.
    shutdown(fd,SHUT_WR); struct timeval tv={2,0}; setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&tv,sizeof tv); char b[8192]; size_t got=0; ssize_t r; while(got<4*1024*1024&&(r=recv(fd,b,sizeof b,0))>0) got+=(size_t)r;
    [_lock lock]; [_conns removeObject:n]; close(fd); [_lock unlock];
} }
- (void)event:(NSString *)name f:(double)f{ dispatch_async(dispatch_get_main_queue(),^{ if(self.onEvent) self.onEvent(name,f); }); }

// Turns a path from the browser into a real one inside the Manga folder, or nil.
static NSString *resolve(NSString *rel){
    NSString *p=MRMangaDir(); for(NSString *c in [rel?:@"" componentsSeparatedByString:@"/"]){ if(!c.length) continue; if([c hasPrefix:@"."]||c.length>255||[c rangeOfString:@"\0" options:NSLiteralSearch].length) return nil; p=[p stringByAppendingPathComponent:c]; }
    char root[PATH_MAX],real[PATH_MAX]; if(!realpath(MRMangaDir().fileSystemRepresentation,root)) return nil;
    NSString *q=p; while(!realpath(q.fileSystemRepresentation,real)){ if(errno!=ENOENT||q.length<=MRMangaDir().length) return nil; q=q.stringByDeletingLastPathComponent; }   // nearest folder that exists
    size_t l=strlen(root); return (!strncmp(real,root,l)&&(real[l]==0||real[l]=='/'))?p:nil;
}
static BOOL hostOK(NSString *h){    // only the iPad's own address: stops other websites from reaching this server through a disguised name
    h=h.lowercaseString; NSRange c=[h rangeOfString:@":" options:NSBackwardsSearch]; if(c.length) h=[h substringToIndex:c.location];
    if([h isEqualToString:@"localhost"]||[h hasSuffix:@".local"]) return YES; struct in_addr a; return h.length&&inet_pton(AF_INET,h.UTF8String,&a)==1;
}
static NSString *uniquePath(NSString *p){ NSFileManager *fm=[NSFileManager defaultManager]; NSString *e=p.pathExtension,*b=p.stringByDeletingPathExtension; for(NSInteger k=2;[fm fileExistsAtPath:p];k++) p=[NSString stringWithFormat:@"%@ (%ld)%@%@",b,(long)k,e.length?@".":@"",e]; return p; }
- (void)handle:(int)fd left:(unsigned long long *)leftp{
    NSMutableData *head=[NSMutableData dataWithLength:MAX_HEAD+1]; char *b=head.mutableBytes; size_t n=0; char *end=NULL;
    while(n<MAX_HEAD){ ssize_t r=recv(fd,b+n,MAX_HEAD-n,0); if(r<0&&errno==EINTR) continue; if(r<=0) return; n+=(size_t)r; b[n]=0; if((end=strstr(b,"\r\n\r\n"))) break; }
    if(!end){ fail(fd,431,@"head",@"Header too long"); return; }
    size_t hl=(size_t)(end-b)+4; NSString *hs=[[NSString alloc] initWithBytes:b length:hl encoding:NSUTF8StringEncoding]; NSArray *lines=[hs componentsSeparatedByString:@"\r\n"], *rq=[lines.firstObject componentsSeparatedByString:@" "]; if(rq.count<3){ fail(fd,400,@"bad",@"Bad request"); return; }
    NSMutableDictionary *h=[NSMutableDictionary dictionary]; for(NSUInteger i=1;i<lines.count;i++){ NSString *l=lines[i]; NSRange c=[l rangeOfString:@":"]; if(c.length) h[[l substringToIndex:c.location].lowercaseString]=[[l substringFromIndex:c.location+1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]; }
    NSString *m=rq[0],*t=rq[1]; NSRange qm=[t rangeOfString:@"?"]; NSString *path=qm.length?[t substringToIndex:qm.location]:t; NSMutableDictionary *q=[NSMutableDictionary dictionary];
    if(qm.length) for(NSString *kv in [[t substringFromIndex:qm.location+1] componentsSeparatedByString:@"&"]){ NSRange e=[kv rangeOfString:@"="]; if(!e.length) continue; NSString *v=unpct([kv substringFromIndex:e.location+1]); if(v) q[[kv substringToIndex:e.location]]=v; }
    if(!hostOK(h[@"host"])){ fail(fd,403,@"host",@"Use the address shown on the iPad"); return; }
    NSFileManager *fm=[NSFileManager defaultManager];
    if([m isEqualToString:@"GET"]&&[path isEqualToString:@"/"]){
        NSMutableString *pg=[NSMutableString stringWithContentsOfFile:_pagePath?:@"" encoding:NSUTF8StringEncoding error:NULL]; [pg replaceOccurrencesOfString:@"@LANG@" withString:MRIsPT()?@"pt":@"en" options:0 range:NSMakeRange(0,pg.length)]; reply(fd,pg?200:500,@"text/html; charset=utf-8",[pg?:@"?" dataUsingEncoding:NSUTF8StringEncoding]); return;
    }
    if(![path hasPrefix:@"/api/"]){ fail(fd,404,@"notfound",@"Not found"); return; }
    if(![h[@"x-mangapad"] isEqualToString:@"1"]){ fail(fd,403,@"origin",@"Open the page served by the iPad"); return; }   // a header other websites can't send here
    NSString *p=resolve(q[@"path"]); if(!p){ fail(fd,403,@"path",T(@"That folder isn't available.",@"Essa pasta não está disponível.")); return; }
    BOOL dir=NO,exists=[fm fileExistsAtPath:p isDirectory:&dir],isRoot=[p isEqualToString:MRMangaDir()]; NSString *op=[path substringFromIndex:5];
    if([m isEqualToString:@"GET"]&&[op isEqualToString:@"list"]){
        if(!exists||!dir){ fail(fd,404,@"notfound",T(@"This folder no longer exists.",@"Esta pasta não existe mais.")); return; } NSMutableArray *e=[NSMutableArray array];
        for(NSString *x in [[fm contentsOfDirectoryAtPath:p error:NULL] sortedArrayUsingSelector:@selector(localizedStandardCompare:)]){ if([x hasPrefix:@"."]) continue; BOOL d=NO; NSString *f=[p stringByAppendingPathComponent:x]; if(![fm fileExistsAtPath:f isDirectory:&d]) continue; [e addObject:@{@"name":x,@"dir":@(d),@"size":d?@0:@([[fm attributesOfItemAtPath:f error:NULL] fileSize])}]; }
        json(fd,200,@{@"entries":e,@"free":@([MRServer freeSpace])}); return;
    }
    if(![m isEqualToString:@"POST"]){ fail(fd,405,@"method",@"Not allowed"); return; }
    if([op isEqualToString:@"delete"]){
        if(!exists||isRoot){ fail(fd,404,@"notfound",T(@"This item no longer exists.",@"Este item não existe mais.")); return; } NSError *er=nil; if(![fm removeItemAtPath:p error:&er]){ fail(fd,500,@"io",er.localizedDescription?:@"?"); return; }
        dispatch_async(dispatch_get_main_queue(),^{ [[MRStore shared] pathRemoved:p]; }); json(fd,200,@{@"ok":@YES}); return;
    }
    NSString *raw=[q[@"name"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; if(!raw.length||[raw hasPrefix:@"."]){ fail(fd,400,@"name",T(@"Choose another name.",@"Escolha outro nome.")); return; } NSString *name=MRSafeName(raw);
    if([op isEqualToString:@"rename"]){
        if(!exists||isRoot){ fail(fd,404,@"notfound",T(@"This item no longer exists.",@"Este item não existe mais.")); return; }
        if(!dir&&[name.pathExtension caseInsensitiveCompare:p.pathExtension]!=NSOrderedSame) name=[name stringByAppendingPathExtension:p.pathExtension];     // keep .cbz even if it was left out
        NSString *to=[p.stringByDeletingLastPathComponent stringByAppendingPathComponent:name]; if([to isEqualToString:p]){ json(fd,200,@{@"ok":@YES}); return; }
        if([fm fileExistsAtPath:to]&&[to caseInsensitiveCompare:p]!=NSOrderedSame){ fail(fd,409,@"exists",T(@"There is already an item with that name.",@"Já existe um item com esse nome.")); return; }
        if(rename(p.fileSystemRepresentation,to.fileSystemRepresentation)){ fail(fd,500,@"io",@(strerror(errno))); return; }
        dispatch_async(dispatch_get_main_queue(),^{ [[MRStore shared] pathMoved:p to:to]; }); json(fd,200,@{@"ok":@YES}); return;
    }
    if(exists&&!dir){ fail(fd,404,@"notfound",T(@"This folder no longer exists.",@"Esta pasta não existe mais.")); return; }
    NSString *dst=[p stringByAppendingPathComponent:name];
    if([op isEqualToString:@"mkdir"]){
        if([fm fileExistsAtPath:dst]){ fail(fd,409,@"exists",T(@"There is already an item with that name.",@"Já existe um item com esse nome.")); return; } NSError *er=nil; if(![fm createDirectoryAtPath:dst withIntermediateDirectories:YES attributes:nil error:&er]){ fail(fd,500,@"io",er.localizedDescription?:@"?"); return; } json(fd,200,@{@"ok":@YES}); return;
    }
    BOOL check=[op isEqualToString:@"check"]; if(!check&&![op isEqualToString:@"upload"]){ fail(fd,404,@"notfound",@"Not found"); return; }
    if(!MRIsBookName(name)&&!MRIsImageName(name)){ fail(fd,415,@"type",T(@"Only CBZ, ZIP, PDF and images can be sent.",@"Só é possível enviar CBZ, ZIP, PDF e imagens.")); return; }
    unsigned long long size=strtoull([(check?q[@"size"]:h[@"content-length"])?:@"0" UTF8String],NULL,10); if(!size){ fail(fd,400,@"empty",T(@"The file is empty.",@"O arquivo está vazio.")); return; }
    if(size+RESERVE>[MRServer freeSpace]){ fail(fd,507,@"space",T(@"There isn't enough space on the iPad.",@"Não há espaço suficiente no iPad.")); return; }
    NSString *mode=q[@"mode"]?:@""; BOOL dd=NO,there=[fm fileExistsAtPath:dst isDirectory:&dd]; if(there&&(dd||(![mode isEqualToString:@"replace"]&&![mode isEqualToString:@"keep"]))){ fail(fd,409,dd?@"name":@"exists",T(@"There is already an item with that name.",@"Já existe um item com esse nome.")); return; }
    if(check){ json(fd,200,@{@"ok":@YES}); return; }
    if([h[@"expect"] length]) sendAll(fd,"HTTP/1.1 100 Continue\r\n\r\n",25);
    // Straight to storage in small pieces: the file never sits in memory.
    NSString *tmp=[MRBaseDir() stringByAppendingPathComponent:[@".upload-" stringByAppendingString:[NSUUID UUID].UUIDString]]; FILE *f=fopen(tmp.fileSystemRepresentation,"wb"); if(!f){ fail(fd,500,@"io",@(strerror(errno))); return; }
    unsigned long long got=n-hl; if(got>size) got=size; BOOL io=fwrite(b+hl,1,(size_t)got,f)==got; char *buf=malloc(CHUNK); double last=0; [self event:name f:0];
    while(io&&buf&&got<size){
        size_t want=size-got<CHUNK?(size_t)(size-got):CHUNK; ssize_t r=recv(fd,buf,want,0); if(r<0&&errno==EINTR) continue; if(r<=0) break; if(fwrite(buf,1,(size_t)r,f)!=(size_t)r){ io=NO; break; } got+=(unsigned long long)r;
        struct timeval tv; gettimeofday(&tv,NULL); double now=tv.tv_sec+tv.tv_usec/1e6; if(now-last>0.4){ last=now; [self event:name f:MIN(0.99,(double)got/(double)size)]; }
    }
    free(buf); if(fclose(f)) io=NO;
    if(!io||got<size){ [fm removeItemAtPath:tmp error:NULL]; [self event:name f:-1]; if(!io) fail(fd,507,@"space",T(@"The iPad couldn't store the file.",@"O iPad não conseguiu guardar o arquivo.")); return; }
    if(MRIsArchiveName(name)){ mrzip *z=mrzip_open(tmp.fileSystemRepresentation); BOOL any=NO; for(size_t i=0;z&&i<z->count&&!any;i++){ NSString *en=@(z->entries[i].name)?:[NSString stringWithCString:z->entries[i].name encoding:NSISOLatin1StringEncoding]; any=en&&MRIsImageName(en); } mrzip_close(z);
        if(!any){ [fm removeItemAtPath:tmp error:NULL]; [self event:name f:-1]; fail(fd,422,@"archive",z?T(@"There are no images in this file.",@"Não há imagens neste arquivo."):T(@"This isn't a working CBZ/ZIP file.",@"Este não é um arquivo CBZ/ZIP válido.")); return; } }
    if(MRIsPDFName(name)){ char hd[1025]={0}; FILE *r=fopen(tmp.fileSystemRepresentation,"rb"); size_t k=r?fread(hd,1,1024,r):0; if(r) fclose(r); BOOL ok=NO; for(size_t i=0;i+5<=k&&!ok;i++) ok=!memcmp(hd+i,"%PDF-",5);
        if(!ok){ [fm removeItemAtPath:tmp error:NULL]; [self event:name f:-1]; fail(fd,422,@"archive",T(@"This isn't a working PDF file.",@"Este não é um arquivo PDF válido.")); return; } }
    if(![fm fileExistsAtPath:p]) [fm createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:NULL];
    if([mode isEqualToString:@"keep"]) dst=uniquePath(dst);
    if(rename(tmp.fileSystemRepresentation,dst.fileSystemRepresentation)){ NSString *e=@(strerror(errno)); [fm removeItemAtPath:tmp error:NULL]; [self event:name f:-1]; fail(fd,500,@"io",e); return; }
    [self event:dst.lastPathComponent f:1]; json(fd,200,@{@"ok":@YES,@"name":dst.lastPathComponent});
}
@end
