#import "MRStore.h"
NSString *const MRStoreChanged=@"MRStoreChanged";
@implementation MRStore{ NSMutableDictionary *_d; BOOL _pending,_telling; dispatch_queue_t _q; }
+ (MRStore *)shared{ static MRStore *s; static dispatch_once_t o; dispatch_once(&o,^{ s=[MRStore new]; }); return s; }
- (NSString *)path{ return [MRBaseDir() stringByAppendingPathComponent:@"state.json"]; }
- (instancetype)init{
    if((self=[super init])){
        _q=dispatch_queue_create("mangapad.store",DISPATCH_QUEUE_SERIAL);
        for(NSString *p in @[self.path,[self.path stringByAppendingString:@".bak"]]){
            NSData *j=[NSData dataWithContentsOfFile:p];
            if(j) _d=MRObj([NSJSONSerialization JSONObjectWithData:j options:NSJSONReadingMutableContainers error:NULL],[NSMutableDictionary class]);
            if(_d) break;
        }
        if(!_d) _d=[NSMutableDictionary dictionary];
        for(NSString *k in @[@"settings",@"progress",@"modes",@"seen",@"pairs"]) if(!MRObj(_d[k],[NSMutableDictionary class])) _d[k]=[NSMutableDictionary dictionary];
        for(NSString *k in @[@"library",@"updates",@"recents"]) if(!MRObj(_d[k],[NSMutableArray class])) _d[k]=[NSMutableArray array];
        for(NSString *a in @[@"library",@"recents"]){ NSMutableArray *l=_d[a]; for(NSInteger x=(NSInteger)l.count-1;x>=0;x--) if([MRObj(l[x],[NSDictionary class])[@"kind"] isEqual:@"pc"]) [l removeObjectAtIndex:x]; }   // the 1.0 PC source is gone
        MRSetPT([self.uiLang isEqualToString:@"pt"]);
    }
    return self;
}
- (void)saveSoon{
    if(_pending) return; _pending=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.0*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ if(self->_pending) [self write:NO]; });
}
- (void)saveNow{ [self write:YES]; }
- (void)write:(BOOL)wait{
    _pending=NO;
    NSData *j=[NSJSONSerialization dataWithJSONObject:_d options:0 error:NULL]; if(!j) return;
    NSString *p=self.path;
    dispatch_block_t b=^{
        NSFileManager *fm=[NSFileManager defaultManager]; NSString *bak=[p stringByAppendingString:@".bak"];
        if([fm fileExistsAtPath:p]){ [fm removeItemAtPath:bak error:NULL]; [fm copyItemAtPath:p toPath:bak error:NULL]; }
        [j writeToFile:p atomically:YES];
    };
    if(wait) dispatch_sync(_q,b); else dispatch_async(_q,b);
}
- (void)changed{       // many changes in a row (grouping 50 files) redraw the screens once
    [self saveSoon]; if(_telling) return; _telling=YES;
    dispatch_async(dispatch_get_main_queue(),^{ self->_telling=NO; [[NSNotificationCenter defaultCenter] postNotificationName:MRStoreChanged object:nil]; });
}
// settings
- (id)s:(NSString *)k or:(id)def{ id v=_d[@"settings"][k]; return [v isKindOfClass:[def isKindOfClass:[NSString class]]?[NSString class]:[def isKindOfClass:[NSArray class]]?[NSArray class]:[NSNumber class]]?v:def; }
- (void)set:(NSString *)k to:(id)v{ if(v) _d[@"settings"][k]=v; [self saveSoon]; }
- (NSString *)uiLang{ return [self s:@"uiLang" or:@"en"]; }
- (void)setUiLang:(NSString *)v{ [self set:@"uiLang" to:v]; MRSetPT([v isEqualToString:@"pt"]); }
- (NSArray *)chapterLangs{ NSArray *a=[self s:@"langs" or:@[@"pt-br",@"en"]]; return a.count?a:@[@"pt-br",@"en"]; }
- (void)setChapterLangs:(NSArray *)v{ [self set:@"langs" to:[v copy]]; }
- (NSString *)readMode{ return [self s:@"mode" or:@"rtl"]; }
- (void)setReadMode:(NSString *)v{ [self set:@"mode" to:v]; }
- (BOOL)twoUp{ return [[self s:@"twoUp" or:@YES] boolValue]; }
- (void)setTwoUp:(BOOL)v{ [self set:@"twoUp" to:@(v)]; }
- (BOOL)dataSaver{ return [[self s:@"saver" or:@YES] boolValue]; }
- (void)setDataSaver:(BOOL)v{ [self set:@"saver" to:@(v)]; }
- (BOOL)autoCheck{ return [[self s:@"auto" or:@YES] boolValue]; }
- (void)setAutoCheck:(BOOL)v{ [self set:@"auto" to:@(v)]; }
- (BOOL)keepAwake{ return [[self s:@"awake" or:@YES] boolValue]; }
- (void)setKeepAwake:(BOOL)v{ [self set:@"awake" to:@(v)]; }
- (NSInteger)theme{ NSInteger t=[[self s:@"theme" or:@0] integerValue]; return t<0||t>2?0:t; }
- (void)setTheme:(NSInteger)v{ [self set:@"theme" to:@(v)]; }
- (NSString *)searchSource{ return MRObj(_d[@"settings"][@"src"],[NSString class]); }
- (void)setSearchSource:(NSString *)v{ if(v.length) _d[@"settings"][@"src"]=v; else [_d[@"settings"] removeObjectForKey:@"src"]; [self saveSoon]; }
static NSString *moved(NSString *s,NSString *from,NSString *to){      // s is a path or "kind:path"; nil if it isn't inside from
    NSRange r=[s rangeOfString:from]; if(!r.length||r.location>5||(r.location&&[s characterAtIndex:r.location-1]!=':')) return nil;
    NSString *rest=[s substringFromIndex:NSMaxRange(r)]; return rest.length&&![rest hasPrefix:@"/"]?nil:[[[s substringToIndex:r.location] stringByAppendingString:to] stringByAppendingString:rest];
}
- (void)pathMoved:(NSString *)from to:(NSString *)to{
    for(NSString *d in @[@"progress",@"modes",@"seen",@"pairs"]) for(NSString *k in [_d[d] allKeys]){ NSString *n=moved(k,from,to); if(n){ _d[d][n]=_d[d][k]; [_d[d] removeObjectForKey:k]; } }
    for(NSMutableDictionary *i in _d[@"library"]){ NSString *o=MRObj(i[@"path"],[NSString class]),*n=o?moved(o,from,to):nil; if(!n) continue; i[@"path"]=n; i[@"key"]=[@"dir:" stringByAppendingString:n]; if([o isEqualToString:from]) i[@"title"]=to.lastPathComponent; NSString *l=MRObj(i[@"lastKey"],[NSString class]); if(l) i[@"lastKey"]=moved(l,from,to)?:l; }
    NSMutableArray *r=_d[@"recents"]; for(NSUInteger x=0;x<r.count;x++){ NSString *o=MRObj(r[x][@"ident"],[NSString class]),*n=o?moved(o,from,to):nil; if(!n) continue; NSMutableDictionary *c=[r[x] mutableCopy]; c[@"ident"]=n; if([o isEqualToString:from]) c[@"title"]=to.lastPathComponent.stringByDeletingPathExtension; r[x]=c; }
    [self changed];
}
- (void)pathRemoved:(NSString *)p{
    for(NSString *d in @[@"progress",@"modes",@"seen",@"pairs"]) for(NSString *k in [_d[d] allKeys]) if(moved(k,p,p)) [_d[d] removeObjectForKey:k];
    for(NSString *a in @[@"library",@"recents"]){ NSMutableArray *l=_d[a]; for(NSInteger x=(NSInteger)l.count-1;x>=0;x--){ NSString *o=MRObj(l[x][[a isEqualToString:@"library"]?@"path":@"ident"],[NSString class]); if(o&&moved(o,p,p)) [l removeObjectAtIndex:x]; } }
    [self changed];
}
- (double)lastCheck{ return [[self s:@"lastCheck" or:@0] doubleValue]; }
- (void)setLastCheck:(double)v{ [self set:@"lastCheck" to:@(v)]; }
- (NSInteger)unseenUpdates{ return [[self s:@"unseen" or:@0] integerValue]; }
- (void)setUnseenUpdates:(NSInteger)v{ [self set:@"unseen" to:@(v)]; [self changed]; }
// library
- (NSArray *)library{ return [_d[@"library"] copy]; }
- (NSMutableDictionary *)itemForKey:(NSString *)key{ for(NSMutableDictionary *i in _d[@"library"]) if([i[@"key"] isEqual:key]) return i; return nil; }
- (void)addItem:(NSDictionary *)item{
    if([self itemForKey:item[@"key"]]) return;
    NSMutableDictionary *m=[item mutableCopy]; m[@"addedAt"]=@([[NSDate date] timeIntervalSince1970]);
    [_d[@"library"] addObject:m]; [self changed];
}
- (void)removeItem:(NSString *)key{ id i=[self itemForKey:key]; if(i){ [_d[@"library"] removeObjectIdenticalTo:i]; [self changed]; } }
- (NSString *)modeForSeries:(NSString *)k{ return k?MRObj(_d[@"modes"][k],[NSString class]):nil; }
- (void)setMode:(NSString *)m forSeries:(NSString *)k{ if(k&&m){ _d[@"modes"][k]=m; [self saveSoon]; } }
- (NSSet *)blanksFor:(NSString *)k{ NSMutableSet *o=[NSMutableSet set]; NSDictionary *d=k?MRObj(_d[@"pairs"][k],[NSDictionary class]):nil; for(id n in MRObj(d[@"b"],[NSArray class])) if(MRObj(n,[NSNumber class])) [o addObject:n]; return o; }
- (BOOL)coverAloneFor:(NSString *)k{ NSDictionary *d=k?MRObj(_d[@"pairs"][k],[NSDictionary class]):nil; NSNumber *n=MRObj(d[@"c"],[NSNumber class]); return n?n.boolValue:YES; }
- (void)setBlanks:(NSSet *)b coverAlone:(BOOL)c forChapter:(NSString *)k{ if(!k) return; if(!b.count&&c) [_d[@"pairs"] removeObjectForKey:k]; else _d[@"pairs"][k]=@{@"b":[b.allObjects sortedArrayUsingSelector:@selector(compare:)]?:@[],@"c":@(c)}; [self saveSoon]; }
// progress
- (NSDictionary *)progressFor:(NSString *)k{ return k?MRObj(_d[@"progress"][k],[NSDictionary class]):nil; }
- (BOOL)isRead:(NSString *)k{ return [[self progressFor:k][@"r"] boolValue]; }
- (void)setPage:(NSInteger)p of:(NSInteger)c forChapter:(NSString *)k{
    if(!k||c<=0) return;
    BOOL r=[self isRead:k]||p>=c-1;
    _d[@"progress"][k]=@{@"p":@(p),@"c":@(c),@"r":@(r),@"t":@((long long)[[NSDate date] timeIntervalSince1970])};
    [self saveSoon];
}
- (void)setRead:(BOOL)r forChapters:(NSArray *)keys{
    for(NSString *k in keys){ if(r) _d[@"progress"][k]=@{@"p":@0,@"c":@0,@"r":@YES,@"t":@((long long)[[NSDate date] timeIntervalSince1970])}; else [_d[@"progress"] removeObjectForKey:k]; }
    [self changed];
}
- (NSDictionary *)seen:(NSString *)k{ return k?MRObj(_d[@"seen"][k],[NSDictionary class]):nil; }
- (void)touchSeries:(NSString *)key chapter:(MRChapter *)c{
    if([key hasPrefix:@"dir:"]) _d[@"seen"][key]=@{@"t":@([[NSDate date] timeIntervalSince1970]),@"title":c.displayTitle?:@""};
    NSMutableDictionary *i=key?[self itemForKey:key]:nil; if(!i) return;
    i[@"readAt"]=@([[NSDate date] timeIntervalSince1970]); i[@"lastKey"]=c.key; i[@"lastTitle"]=c.displayTitle;
    [self saveSoon];
}
- (void)addRecent:(MRChapter *)c{
    NSMutableArray *r=_d[@"recents"];
    for(NSInteger i=(NSInteger)r.count-1;i>=0;i--){ MRChapter *o=[MRChapter fromDict:r[i]]; if(!o||[o.key isEqualToString:c.key]) [r removeObjectAtIndex:i]; }
    [r insertObject:[c toDict] atIndex:0]; while(r.count>10) [r removeLastObject];
    [self saveSoon];
}
- (NSArray *)recents{ return [_d[@"recents"] copy]; }
- (NSArray *)updates{ return [_d[@"updates"] copy]; }
- (void)addUpdates:(NSArray *)u{
    if(!u.count) return;
    NSMutableArray *a=_d[@"updates"]; [a insertObjects:u atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,u.count)]];
    while(a.count>300) [a removeLastObject];
    [self set:@"unseen" to:@(self.unseenUpdates+(NSInteger)u.count)]; [self changed];
}
- (void)clearUpdates{ [_d[@"updates"] removeAllObjects]; [self set:@"unseen" to:@0]; [self changed]; }
// one cache file per source and series: Lists/md_<uuid>.json
- (NSString *)chPath:(NSString *)m source:(NSString *)src{
    NSString *d=[MRBaseDir() stringByAppendingPathComponent:@"Lists"]; MREnsureDir(d);
    return [d stringByAppendingPathComponent:[MRSafeName([NSString stringWithFormat:@"%@_%@",src?:@"md",m?:@""]) stringByAppendingString:@".json"]];
}
- (NSArray *)cachedChapters:(NSString *)m forSource:(NSString *)src{
    NSData *j=m?[NSData dataWithContentsOfFile:[self chPath:m source:src]]:nil; if(!j) return nil;
    NSArray *a=MRObj([NSJSONSerialization JSONObjectWithData:j options:0 error:NULL],[NSArray class]); if(!a) return nil;
    NSMutableArray *o=[NSMutableArray array]; for(id d in a){ MRChapter *c=[MRChapter fromDict:d]; if(c) [o addObject:c]; }
    return o;
}
- (void)cacheChapters:(NSArray *)ch forManga:(NSString *)m source:(NSString *)src{
    NSMutableArray *a=[NSMutableArray array]; for(MRChapter *c in ch) [a addObject:[c toDict]];
    NSString *p=[self chPath:m source:src]; dispatch_async(_q,^{ [[NSJSONSerialization dataWithJSONObject:a options:0 error:NULL] writeToFile:p atomically:YES]; });
}
@end