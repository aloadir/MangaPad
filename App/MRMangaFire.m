#import "MRMangaFire.h"
#import "MRStore.h"
#define D(x) MRObj(x,[NSDictionary class])
#define A(x) MRObj(x,[NSArray class])
#define S(x) MRObj(x,[NSString class])
static NSString *const API=@"https://mangafire.to/api";
// Strings and numbers both stand for text: ids and chapter numbers arrive with both shapes.
static NSString *str(id v){ if(S(v)) return v; NSNumber *n=MRObj(v,[NSNumber class]); return n?[n stringValue]:nil; }
static NSError *bad(void){ return MRError(T(@"MangaFire sent an answer the app doesn't understand.",@"O MangaFire enviou uma resposta que o app não entende.")); }

@implementation MRMangaFire
+ (MRManga *)parseManga:(id)j{
    j=D(j); NSString *ident=str(j[@"id"])?:str(j[@"hid"]); if(!j||!ident.length) return nil;
    MRManga *m=[MRManga new]; m.ident=ident; m.source=@"mf";
    m.title=str(j[@"title"])?:@"?";
    m.desc=[str(j[@"description"])?:str(j[@"synopsis"])?:@"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    m.status=str(j[@"status"]);
    NSDictionary *poster=D(j[@"poster"]);
    m.coverURLString=str(poster[@"large"])?:str(poster[@"medium"])?:str(poster[@"small"])?:str(j[@"poster"])?:str(j[@"cover"]);
    NSMutableArray *au=[NSMutableArray array];
    for(id a in A(j[@"authors"])){ NSString *n=str(a)?:str(D(a)[@"title"]); if(n.length) [au addObject:n]; }
    if(au.count) m.author=[au componentsJoinedByString:@", "];
    NSMutableArray *ls=[NSMutableArray array]; for(id l in A(j[@"languages"])){ if(str(l)) [ls addObject:str(l)]; } m.langs=ls;
    return m;
}
+ (MRChapter *)parseChapter:(id)j manga:(NSString *)ident{
    j=D(j); NSString *cid=str(j[@"id"]); if(!j||!cid.length) return nil;
    MRChapter *c=[MRChapter new]; c.kind=@"mf"; c.ident=cid; c.mangaId=ident;
    c.number=str(j[@"number"]); c.volume=str(j[@"volume"]); c.title=str(j[@"name"])?:str(j[@"title"]);
    c.lang=str(j[@"language"])?:str(j[@"lang"]); c.group=str(j[@"group"]);
    c.readableAt=str(j[@"updated_at"])?:str(j[@"created_at"])?:str(j[@"date"])?:@"";
    c.pages=[MRObj(j[@"pages"],[NSNumber class]) integerValue];
    return c;
}
+ (MRRequest *)search:(NSString *)text offset:(NSInteger)off done:(void(^)(NSArray *,NSInteger,NSError *))done{
    NSInteger page=off/30+1;
    NSMutableString *u=[NSMutableString stringWithFormat:@"%@/titles?page=%ld",API,(long)page];
    if(text.length) [u appendFormat:@"&search=%@",MREnc(text)];
    return [[MRHTTP shared] get:u priority:50 done:^(MRResponse *r){
        NSDictionary *j=D([r json]); NSArray *items=A(j[@"items"]);
        if(r.error||!items){ done(nil,0,r.error?:bad()); return; }
        NSMutableArray *o=[NSMutableArray array]; for(id it in items){ MRManga *m=[self parseManga:it]; if(m) [o addObject:m]; }
        BOOL more=[MRObj(D(j[@"meta"])[@"hasNext"],[NSNumber class]) boolValue];
        done(o,more?off+(NSInteger)o.count+1:off+(NSInteger)o.count,nil);
    }];
}
+ (void)manga:(NSString *)ident done:(void(^)(MRManga *,NSError *))done{
    [[MRHTTP shared] get:[NSString stringWithFormat:@"%@/titles/%@",API,MREnc(ident)] priority:50 done:^(MRResponse *r){
        MRManga *m=r.error?nil:[self parseManga:D([r json])[@"data"]];
        done(m,m?nil:r.error?:MRError(T(@"Not found.",@"Não encontrado.")));
    }];
}
+ (void)chaptersOf:(NSString *)ident done:(void(^)(NSArray *,NSError *))done{
    NSArray *langs=[MRStore shared].chapterLangs; if(!langs.count) langs=@[@"en"];
    [self langAt:0 of:ident langs:langs all:[NSMutableArray array] done:done];
}
// Fetch every language the site has, one after the other, then merge and sort. The series
// page filters by the languages chosen in Settings; the site may not announce a page count
// per language, so unfiltered pages until the well runs dry is the least-worst shape.
+ (void)allChaptersOf:(NSString *)ident done:(void(^)(NSArray *,NSError *))done{ [self chaptersOf:ident done:done]; }
+ (void)langAt:(NSInteger)li of:(NSString *)ident langs:(NSArray *)langs all:(NSMutableArray *)all done:(void(^)(NSArray *,NSError *))done{
    if(li>=(NSInteger)langs.count){ done(MRSortChapters(all),nil); return; }
    [self page:1 of:ident lang:langs[li] all:all done:^(NSError *e){
        if(e){ done(nil,e); return; }
        [self langAt:li+1 of:ident langs:langs all:all done:done];
    }];
}
+ (void)page:(NSInteger)p of:(NSString *)ident lang:(NSString *)lang all:(NSMutableArray *)all done:(void(^)(NSError *))done{
    NSString *u=[NSString stringWithFormat:@"%@/titles/%@/chapters?language=%@&page=%ld",API,MREnc(ident),MREnc(lang),(long)p];
    [[MRHTTP shared] get:u priority:40 done:^(MRResponse *r){
        NSDictionary *j=D([r json]); NSArray *items=A(j[@"items"]);
        if(r.error||!items){ done(r.error?:bad()); return; }
        for(id it in items){ MRChapter *c=[self parseChapter:it manga:ident]; if(c) [all addObject:c]; }
        BOOL more=[MRObj(D(j[@"meta"])[@"hasNext"],[NSNumber class]) boolValue];
        if(more&&p<25) [self page:p+1 of:ident lang:lang all:all done:done]; else done(nil);   // 25 pages of 200 is 5000 chapters: enough
    }];
}
+ (void)pagesOf:(MRChapter *)c done:(void(^)(NSArray *,NSError *))done{
    NSString *u=[NSString stringWithFormat:@"%@/chapters/%@",API,MREnc(c.ident)];
    [[MRHTTP shared] get:u priority:35 done:^(MRResponse *r){
        NSDictionary *j=D(r.error?nil:[r json]), *data=D(j[@"data"]); NSArray *pg=A(data[@"pages"])?:A(j[@"pages"]);
        NSMutableArray *urls=[NSMutableArray array];
        for(id p in pg){ NSString *s=str(p)?:str(D(p)[@"url"])?:str(D(p)[@"img"]); if(s.length) [urls addObject:s]; }
        if(!urls.count){ done(nil,r.error?:bad()); return; }
        done(urls,nil);
    }];
}
@end