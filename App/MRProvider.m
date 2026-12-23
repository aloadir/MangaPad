#import "MRProvider.h"
#import "MRStore.h"
#import "MRDownloader.h"
#import "MRMangaFire.h"
#include "MRZip.h"
BOOL MRIsImageData(NSData *d){
    if(d.length<12) return NO; const uint8_t *b=d.bytes;
    return (b[0]==0xFF&&b[1]==0xD8)||!memcmp(b,"\x89PNG",4)||!memcmp(b,"GIF8",4)||!memcmp(b,"BM",2)||!memcmp(b,"II*\0",4)||!memcmp(b,"MM\0*",4)||(!memcmp(b,"RIFF",4)&&!memcmp(b+8,"WEBP",4));
}
static dispatch_queue_t ioq(void){ static dispatch_queue_t q; static dispatch_once_t o; dispatch_once(&o,^{ q=dispatch_queue_create("mangapad.io",DISPATCH_QUEUE_SERIAL); }); return q; }
static void onMain(dispatch_block_t b){ dispatch_async(dispatch_get_main_queue(),b); }
NSString *MRDownloadDirFor(NSString *m,NSString *c){ return [[MRDownloadsDir() stringByAppendingPathComponent:MRSafeName(m)] stringByAppendingPathComponent:MRSafeName(c)]; }

@interface MRProvider(){ @public BOOL _dead; }
@end
@implementation MRProvider
- (void)prepare:(void(^)(NSError *))d{ d(MRError(@"?")); }
- (void)page:(NSInteger)i done:(void(^)(NSData *,NSError *))d{ d(nil,MRError(@"?")); }
- (id)drawPage:(NSInteger)i w:(double)mw h:(double)mh pixels:(double)mp{ return nil; }
- (void)cancel{ _dead=YES; }
@end

// ---- CBZ / ZIP
@interface MRZipProvider : MRProvider{ NSString *_path; mrzip *_z; NSArray *_idx; } @end
@implementation MRZipProvider
- (instancetype)initWithPath:(NSString *)p{ if((self=[super init])) _path=[p copy]; return self; }
- (void)dealloc{ if(_z) mrzip_close(_z); }
- (void)prepare:(void(^)(NSError *))done{
    dispatch_async(ioq(),^{
        mrzip *z=mrzip_open(self->_path.fileSystemRepresentation); NSMutableArray *a=[NSMutableArray array];
        for(size_t i=0;z&&i<z->count;i++){
            NSString *n=@(z->entries[i].name)?:[NSString stringWithCString:z->entries[i].name encoding:NSISOLatin1StringEncoding];
            if(n&&MRIsImageName(n)) [a addObject:@[n,@(i)]];
        }
        [a sortUsingComparator:^NSComparisonResult(NSArray *x,NSArray *y){ return [x[0] localizedStandardCompare:y[0]]; }];
        onMain(^{
            self->_z=z; self->_idx=a; self.count=(NSInteger)a.count;
            done(!z?MRError(T(@"This file can't be opened. It may be incomplete or not a real CBZ/ZIP.",@"Não foi possível abrir este arquivo. Ele pode estar incompleto ou não ser um CBZ/ZIP.")):a.count?nil:MRError(T(@"There are no images in this file.",@"Não há imagens neste arquivo.")));
        });
    });
}
- (void)page:(NSInteger)i done:(void(^)(NSData *,NSError *))done{
    if(i<0||i>=(NSInteger)_idx.count){ done(nil,MRError(@"?")); return; }
    size_t n=(size_t)[_idx[i][1] unsignedLongLongValue];
    dispatch_async(ioq(),^{
        void *b=NULL; size_t l=0; NSData *d=nil;
        if(!self->_dead){ int r=mrzip_read(self->_z,n,&b,&l); if(!r) d=[NSData dataWithBytesNoCopy:b length:l freeWhenDone:YES]; }
        onMain(^{ if(!self->_dead) done(d,d?nil:MRError(T(@"This page is damaged in the file.",@"Esta página está danificada no arquivo."))); });
    });
}
@end

// ---- folder of images (also used for downloaded chapters)
@interface MRDirProvider : MRProvider{ NSString *_path; NSArray *_files; } @end
@implementation MRDirProvider
- (instancetype)initWithPath:(NSString *)p{ if((self=[super init])) _path=[p copy]; return self; }
- (void)prepare:(void(^)(NSError *))done{
    dispatch_async(ioq(),^{
        NSMutableArray *a=[NSMutableArray array];
        for(NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:self->_path error:NULL]) if(MRIsImageName(n)) [a addObject:n];
        [a sortUsingSelector:@selector(localizedStandardCompare:)];
        onMain(^{ self->_files=a; self.count=(NSInteger)a.count; done(a.count?nil:MRError(T(@"There are no images here.",@"Não há imagens aqui."))); });
    });
}
- (void)page:(NSInteger)i done:(void(^)(NSData *,NSError *))done{
    if(i<0||i>=(NSInteger)_files.count){ done(nil,MRError(@"?")); return; }
    NSString *p=[_path stringByAppendingPathComponent:_files[i]];
    dispatch_async(ioq(),^{ NSData *d=self->_dead?nil:[NSData dataWithContentsOfFile:p]; onMain(^{ if(!self->_dead) done(d,d?nil:MRError(T(@"This page couldn't be read.",@"Não foi possível ler esta página."))); }); });
}
@end

// ---- pages over the network, with a disk cache
@interface MRNetProvider : MRProvider{ @public MRChapter *_c; NSMutableDictionary *_reqs; } @end
@implementation MRNetProvider
- (instancetype)initWithChapter:(MRChapter *)c{ if((self=[super init])){ _c=c; _reqs=[NSMutableDictionary dictionary]; self.priority=30; } return self; }
- (NSString *)cacheFile:(NSInteger)i{ return [[MRCacheDir() stringByAppendingPathComponent:MRHashKey(_c.key)] stringByAppendingFormat:@"-%@-%ld",[self variant],(long)i]; }
- (NSString *)variant{ return @"p"; }
- (void)cancel{ [super cancel]; for(MRRequest *r in _reqs.allValues) [r cancel]; [_reqs removeAllObjects]; }
- (void)page:(NSInteger)i done:(void(^)(NSData *,NSError *))done{
    if(i<0||i>=self.count){ done(nil,MRError(@"?")); return; }
    NSString *f=[self cacheFile:i];
    dispatch_async(ioq(),^{
        NSData *d=[NSData dataWithContentsOfFile:f];
        onMain(^{ if(self->_dead) return; if(MRIsImageData(d)) done(d,nil); else [self fetch:i attempt:0 done:^(NSData *n,NSError *e){
            if(n) dispatch_async(ioq(),^{ [n writeToFile:f atomically:YES]; });
            done(n,e); }]; });
    });
}
- (void)fetch:(NSInteger)i attempt:(NSInteger)k done:(void(^)(NSData *,NSError *))done{ done(nil,nil); }
@end

@interface MRMDProvider : MRNetProvider{ BOOL _saver; NSString *_base,*_hash; NSArray *_files; NSDate *_at; NSMutableArray *_waiting; } @end
@implementation MRMDProvider
- (instancetype)initWithChapter:(MRChapter *)c saver:(BOOL)s{ if((self=[super initWithChapter:c])){ _saver=s; } return self; }
- (NSString *)variant{ return _saver?@"s":@"o"; }
- (void)prepare:(void(^)(NSError *))done{ [self server:done]; }
- (void)server:(void(^)(NSError *))done{          // asks MangaDex which image server to use; simultaneous callers share one request
    if(_waiting){ [_waiting addObject:[done copy]]; return; }
    _waiting=[NSMutableArray arrayWithObject:[done copy]];
    _reqs[@"prep"]=[[MRHTTP shared] get:[@"https://api.mangadex.org/at-home/server/" stringByAppendingString:MREnc(_c.ident)] priority:self.priority+30 done:^(MRResponse *r){
        NSDictionary *j=MRObj([r json],[NSDictionary class]), *ch=MRObj(j[@"chapter"],[NSDictionary class]);
        NSString *base=MRObj(j[@"baseUrl"],[NSString class]), *hash=MRObj(ch[@"hash"],[NSString class]);
        NSArray *data=MRObj(ch[@"data"],[NSArray class]), *sv=MRObj(ch[@"dataSaver"],[NSArray class]);
        NSError *e=r.error;
        if(!e){
            NSArray *use=(self->_saver&&sv.count)?sv:data; if(use!=sv) self->_saver=NO;
            if(base&&hash&&use.count){ self->_base=base; self->_hash=hash; self->_files=use; self->_at=[NSDate date]; self.count=(NSInteger)use.count; }
            else e=MRError(T(@"MangaDex has no pages for this chapter.",@"O MangaDex não tem páginas para este capítulo."));
        }
        NSArray *w=self->_waiting; self->_waiting=nil; for(void(^b)(NSError *) in w) b(e);
    }];
}
- (void)fetch:(NSInteger)i attempt:(NSInteger)k done:(void(^)(NSData *,NSError *))done{
    if(!_at||-[_at timeIntervalSinceNow]>14*60){          // server addresses are only good for 15 minutes
        [self server:^(NSError *e){ if(e) done(nil,e); else [self load:i attempt:k done:done]; }]; return;
    }
    [self load:i attempt:k done:done];
}
- (void)load:(NSInteger)i attempt:(NSInteger)k done:(void(^)(NSData *,NSError *))done{
    if(i>=(NSInteger)_files.count){ done(nil,MRError(@"?")); return; }
    NSString *base=_base, *u=[NSString stringWithFormat:@"%@/%@/%@/%@",base,_saver?@"data-saver":@"data",_hash,_files[i]];
    _reqs[@(i)]=[[MRHTTP shared] get:u priority:self.priority done:^(MRResponse *r){
        [self->_reqs removeObjectForKey:@(i)]; BOOL ok=!r.error&&MRIsImageData(r.data);
        if([base rangeOfString:@"mangadex.org"].length==0) [self report:u ok:ok r:r];
        if(ok){ done(r.data,nil); return; }
        if(k<2){ if([self->_base isEqualToString:base]) self->_at=nil; [self fetch:i attempt:k+1 done:done]; }
        else done(nil,r.error?:MRError(T(@"This page didn't load.",@"Esta página não carregou.")));
    }];
}
- (void)report:(NSString *)u ok:(BOOL)ok r:(MRResponse *)r{     // MangaDex asks clients to report each volunteer-server load
    NSDictionary *d=@{@"url":u,@"success":@(ok),@"cached":@([[r.headers[@"x-cache"] uppercaseString] hasPrefix:@"HIT"]),@"bytes":@(r.data.length),@"duration":@(r.ms)};
    MRRequest *q=[MRRequest new]; q.url=@"https://api.mangadex.network/report"; q.priority=1;
    q.body=[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:NULL] encoding:NSUTF8StringEncoding];
    [[MRHTTP shared] start:q];
}
@end

// ---- MangaFire pages, reusing the disk cache and queue of MRNetProvider
@interface MRMFProvider : MRNetProvider{ NSArray *_urls; NSMutableArray *_waiting; } @end
@implementation MRMFProvider
- (NSString *)variant{ return @"f"; }
- (void)prepare:(void(^)(NSError *))done{
    if(_urls.count){ done(nil); return; }
    if(_waiting){ [_waiting addObject:[done copy]]; return; }     // simultaneous callers share one request
    _waiting=[NSMutableArray arrayWithObject:[done copy]];
    [MRMangaFire pagesOf:self->_c done:^(NSArray *u,NSError *e){
        if(!e&&!u.count) e=MRError(T(@"MangaFire has no pages for this chapter.",@"O MangaFire não tem páginas para este capítulo."));
        if(!e){ self->_urls=u; self.count=(NSInteger)u.count; }
        NSArray *w=self->_waiting; self->_waiting=nil; for(void(^b)(NSError *) in w) b(e);
    }];
}
- (void)fetch:(NSInteger)i attempt:(NSInteger)k done:(void(^)(NSData *,NSError *))done{
    if(i>=(NSInteger)_urls.count){ done(nil,MRError(@"?")); return; }
    _reqs[@(i)]=[[MRHTTP shared] get:_urls[i] priority:self.priority done:^(MRResponse *r){
        [self->_reqs removeObjectForKey:@(i)]; BOOL ok=!r.error&&MRIsImageData(r.data);
        if(ok){ done(r.data,nil); return; }
        if(k<2) [self fetch:i attempt:k+1 done:done];
        else done(nil,r.error?:MRError(T(@"This page didn't load.",@"Esta página não carregou.")));
    }];
}
@end

@implementation MRProvider(Make)
+ (MRProvider *)providerFor:(MRChapter *)c{
    if(MRIsOnlineKind(c.kind)){
        if(MRIsDownloaded(c.ident)) return [[MRDirProvider alloc] initWithPath:MRDownloadDirFor(c.mangaId,c.ident)];
        return [self onlineProviderFor:c saver:[MRStore shared].dataSaver];
    }
    if([c.kind isEqualToString:@"dir"]) return [[MRDirProvider alloc] initWithPath:c.ident];
    if(MRIsPDFName(c.ident)){ Class k=NSClassFromString(@"MRPDFProvider"); return [(MRDirProvider *)[k alloc] initWithPath:c.ident]; }   // lives with the drawing code
    return [[MRZipProvider alloc] initWithPath:c.ident];
}
+ (MRProvider *)onlineProviderFor:(MRChapter *)c saver:(BOOL)s{
    if([c.kind isEqualToString:@"mf"]) return [[MRMFProvider alloc] initWithChapter:c];
    return [[MRMDProvider alloc] initWithChapter:c saver:s];
}
@end
