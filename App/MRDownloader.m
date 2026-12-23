#import "MRDownloader.h"
#import "MRProvider.h"
#import "MRMangaDex.h"
#import "MRMangaFire.h"
#import "MRStore.h"
NSString *const MRDownloadsChanged=@"MRDownloadsChanged";
NSString *const MRUpdaterChanged=@"MRUpdaterChanged";
BOOL MRIsDownloaded(NSString *c){ return [[MRDownloader shared] isDone:c]; }
@implementation MRDownloader{ NSMutableDictionary *_done; NSMutableArray *_queue,*_failed; NSMutableSet *_ids; MRProvider *_p; NSString *_cur; double _frac; }
+ (MRDownloader *)shared{ static MRDownloader *s; static dispatch_once_t o; dispatch_once(&o,^{ s=[MRDownloader new]; }); return s; }
- (NSString *)qpath{ return [MRDownloadsDir() stringByAppendingPathComponent:@"queue.json"]; }
- (instancetype)init{
    if((self=[super init])){
        _done=[NSMutableDictionary dictionary]; _failed=[NSMutableArray array]; _queue=[NSMutableArray array]; _ids=[NSMutableSet set];
        NSFileManager *fm=[NSFileManager defaultManager]; NSString *root=MRDownloadsDir();
        for(NSString *m in [fm contentsOfDirectoryAtPath:root error:NULL]){ NSString *md=[root stringByAppendingPathComponent:m];
            for(NSString *c in [fm contentsOfDirectoryAtPath:md error:NULL]) if([fm fileExistsAtPath:[[md stringByAppendingPathComponent:c] stringByAppendingPathComponent:@"chapter.json"]]) _done[c]=m; }
        NSData *q=[NSData dataWithContentsOfFile:self.qpath];
        for(id d in q?MRObj([NSJSONSerialization JSONObjectWithData:q options:0 error:NULL],[NSArray class]):nil){ MRChapter *c=[MRChapter fromDict:MRObj(d,[NSDictionary class])[@"c"]]; if(c&&!_done[c.ident]){ [_queue addObject:d]; [_ids addObject:c.ident]; } }
        dispatch_async(dispatch_get_main_queue(),^{ [self pump]; });
    }
    return self;
}
- (void)changed{
    [[NSJSONSerialization dataWithJSONObject:_queue options:0 error:NULL] writeToFile:self.qpath atomically:YES];
    [self notify];
}
- (void)notify{ [[NSNotificationCenter defaultCenter] postNotificationName:MRDownloadsChanged object:nil]; }
- (BOOL)isDone:(NSString *)c{ return c&&_done[c]!=nil; }
- (NSNumber *)progressOf:(NSString *)c{ if([_cur isEqualToString:c]) return @(_frac); return c&&[_ids containsObject:c]?@0:nil; }
- (NSArray *)queue{ return [_queue copy]; }
- (NSArray *)failed{ return [_failed copy]; }
- (void)add:(NSArray *)chs title:(NSString *)t{
    for(MRChapter *c in chs){
        if(!MRIsOnlineKind(c.kind)||c.externalURL.length||_done[c.ident]||[self progressOf:c.ident]) continue;
        [self dropFailed:c.ident]; [_queue addObject:@{@"c":[c toDict],@"title":t?:@""}]; [_ids addObject:c.ident];
    }
    [self changed]; [self pump];
}
- (void)dropFailed:(NSString *)c{ for(NSInteger i=(NSInteger)_failed.count-1;i>=0;i--) if([_failed[i][@"c"][@"ident"] isEqual:c]) [_failed removeObjectAtIndex:i]; }
- (void)retryFailed{ NSArray *f=[_failed copy]; [_failed removeAllObjects]; for(NSDictionary *d in f){ [_queue addObject:@{@"c":d[@"c"],@"title":d[@"title"]}]; [_ids addObject:d[@"c"][@"ident"]]; } [self changed]; [self pump]; }
- (void)remove:(NSArray *)ids{
    for(NSString *c in ids){
        NSString *m=_done[c]; [self dropFailed:c]; [_ids removeObject:c];
        for(NSInteger i=(NSInteger)_queue.count-1;i>=0;i--) if([_queue[i][@"c"][@"ident"] isEqual:c]){ m=_queue[i][@"c"][@"mangaId"]; [_queue removeObjectAtIndex:i]; }
        if([_cur isEqualToString:c]){ [_p cancel]; _p=nil; _cur=nil; }
        if(m) [[NSFileManager defaultManager] removeItemAtPath:MRDownloadDirFor(m,c) error:NULL];
        [_done removeObjectForKey:c];
    }
    [self changed]; [self pump];
}
- (NSArray *)mangaFolders{
    NSCountedSet *s=[NSCountedSet set]; for(NSString *m in _done.allValues) [s addObject:m];
    NSMutableArray *o=[NSMutableArray array];
    for(NSString *m in s){ NSData *j=[NSData dataWithContentsOfFile:[[MRDownloadsDir() stringByAppendingPathComponent:m] stringByAppendingPathComponent:@"manga.json"]];
        NSString *t=j?MRObj(MRObj([NSJSONSerialization JSONObjectWithData:j options:0 error:NULL],[NSDictionary class])[@"title"],[NSString class]):nil;
        [o addObject:@{@"id":m,@"title":t?:m,@"count":@([s countForObject:m])}]; }
    [o sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){ return [a[@"title"] localizedStandardCompare:b[@"title"]]; }];
    return o;
}
- (void)removeManga:(NSString *)m{ [self remove:[_done allKeysForObject:m]]; [[NSFileManager defaultManager] removeItemAtPath:[MRDownloadsDir() stringByAppendingPathComponent:MRSafeName(m)] error:NULL]; }
- (void)pump{
    if(_cur||!_queue.count) return;
    NSDictionary *job=_queue[0]; MRChapter *c=[MRChapter fromDict:job[@"c"]];
    if(!c.mangaId){ [_queue removeObjectAtIndex:0]; if(c) [_ids removeObject:c.ident]; [self pump]; return; }
    _cur=c.ident; _frac=0; NSString *dir=MRDownloadDirFor(c.mangaId,c.ident); MREnsureDir(dir);
    [[NSJSONSerialization dataWithJSONObject:@{@"title":job[@"title"]?:@""} options:0 error:NULL] writeToFile:[dir.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"manga.json"] atomically:YES];
    MRProvider *p=[MRProvider onlineProviderFor:c saver:[MRStore shared].dataSaver]; p.priority=10; _p=p;
    [p prepare:^(NSError *e){ if(self->_p!=p) return; if(e) [self end:job error:e]; else [self step:0 job:job dir:dir p:p]; }];
    [self notify];
}
- (void)step:(NSInteger)i job:(NSDictionary *)job dir:(NSString *)dir p:(MRProvider *)p{
    if(_p!=p) return;
    if(i>=p.count){
        [[NSJSONSerialization dataWithJSONObject:job[@"c"] options:0 error:NULL] writeToFile:[dir stringByAppendingPathComponent:@"chapter.json"] atomically:YES];
        MRChapter *c=[MRChapter fromDict:job[@"c"]]; _done[MRSafeName(c.ident)]=MRSafeName(c.mangaId); [self end:job error:nil]; return;
    }
    _frac=(double)i/(double)p.count; [self notify];
    NSString *f=[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%04ld.jpg",(long)i]];
    if([[NSFileManager defaultManager] fileExistsAtPath:f]){ dispatch_async(dispatch_get_main_queue(),^{ [self step:i+1 job:job dir:dir p:p]; }); return; }
    [p page:i done:^(NSData *d,NSError *e){
        if(self->_p!=p) return;
        if(!d){ [self end:job error:e]; return; }
        if(![d writeToFile:f atomically:YES]){ [self end:job error:MRError(T(@"The iPad is out of space.",@"O iPad está sem espaço."))]; return; }
        [self step:i+1 job:job dir:dir p:p];
    }];
}
- (void)end:(NSDictionary *)job error:(NSError *)e{
    [_p cancel]; _p=nil; _cur=nil; [_queue removeObjectIdenticalTo:job]; [_ids removeObject:job[@"c"][@"ident"]];
    if(e) [_failed addObject:@{@"c":job[@"c"],@"title":job[@"title"]?:@"",@"error":e.localizedDescription?:@""}];
    [self changed];
    // One chapter every 2 seconds at most, so a long queue doesn't burst any one source.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((e?5:2)*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [self pump]; });
}
@end

@implementation MRUpdater{ NSMutableArray *_todo; NSInteger _found,_errors,_total; }
+ (MRUpdater *)shared{ static MRUpdater *s; static dispatch_once_t o; dispatch_once(&o,^{ s=[MRUpdater new]; }); return s; }
- (void)say:(NSString *)s{ _status=[s copy]; [[NSNotificationCenter defaultCenter] postNotificationName:MRUpdaterChanged object:nil]; }
- (void)checkIfDue{ MRStore *s=[MRStore shared]; if(s.autoCheck&&[[NSDate date] timeIntervalSince1970]-s.lastCheck>3*3600) [self check]; }
- (void)check{
    if(_running) return; _todo=[NSMutableArray array]; _found=_errors=0;
    for(NSDictionary *i in [MRStore shared].library) if(MRIsOnlineKind(i[@"kind"])) [_todo addObject:i[@"key"]];
    _total=(NSInteger)_todo.count;
    if(!_total){ [self say:T(@"No series from online sources in your library yet.",@"Ainda não há séries de fontes online na biblioteca.")]; return; }
    _running=YES; [self next];
}
- (void)next{
    if(!_todo.count){
        _running=NO; if(_errors<_total) [MRStore shared].lastCheck=[[NSDate date] timeIntervalSince1970];
        NSString *s=_found?[NSString stringWithFormat:T(@"%ld new",@"%ld novos"),(long)_found]:T(@"Nothing new",@"Nada novo");
        if(_errors) s=[s stringByAppendingFormat:T(@" · %ld series couldn't be checked",@" · %ld séries não puderam ser verificadas"),(long)_errors];
        [self say:s]; return;
    }
    NSString *key=_todo[0]; [_todo removeObjectAtIndex:0];
    [self say:[NSString stringWithFormat:T(@"Checking %ld of %ld…",@"Verificando %ld de %ld…"),(long)(_total-(NSInteger)_todo.count),(long)_total]];
    NSDictionary *item=[[MRStore shared] itemForKey:key]; MRManga *m=[MRManga fromDict:item[@"manga"]];
    if(!m){ [self next]; return; }
    void(^recv)(NSArray *,NSError *)=^(NSArray *chs,NSError *e){
        NSMutableDictionary *it=[[MRStore shared] itemForKey:key];
        if(e) self->_errors++;
        else if(it){
            // The newest release date already seen, in the source's own clock (ISO dates sort as text).
            NSString *mark=MRObj(it[@"watermark"],[NSString class]), *newest=mark?:@""; NSMutableArray *add=[NSMutableArray array];
            for(MRChapter *c in chs){
                if([c.readableAt compare:newest]==NSOrderedDescending) newest=c.readableAt;
                if(mark&&[c.readableAt compare:mark]==NSOrderedDescending&&!c.externalURL.length) [add addObject:@{@"manga":[m toDict],@"title":m.title?:@"",@"chapter":[c toDict],@"t":@([[NSDate date] timeIntervalSince1970])}];
            }
            it[@"watermark"]=newest; it[@"fresh"]=@([it[@"fresh"] integerValue]+(NSInteger)add.count);
            self->_found+=(NSInteger)add.count; if(add.count) [[MRStore shared] addUpdates:add]; else [[MRStore shared] saveSoon];
        }
        [self next];
    };
    if([m.source isEqualToString:@"mf"]) [MRMangaFire chaptersOf:m.ident done:recv];
    else [MRMangaDex latestOf:m.ident langs:[MRStore shared].chapterLangs done:recv];
}
@end
