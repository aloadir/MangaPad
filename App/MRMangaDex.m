#import "MRMangaDex.h"
#import "MRStore.h"
#define D(x) MRObj(x,[NSDictionary class])
#define A(x) MRObj(x,[NSArray class])
#define S(x) MRObj(x,[NSString class])
static NSString *const API=@"https://api.mangadex.org";
static NSString *langQ(NSString *name, NSArray *langs){ NSMutableString *q=[NSMutableString string]; for(NSString *l in langs) [q appendFormat:@"&%@[]=%@",name,MREnc(l)]; return q; }
static NSString *pick(NSDictionary *d, NSArray *order){
    d=D(d); for(NSString *k in order) if([S(d[k]) length]) return d[k];
    for(id v in d.allValues) if([S(v) length]) return v;
    return nil;
}
@implementation MRMangaDex
+ (MRManga *)parseManga:(id)j{
    j=D(j); NSDictionary *a=D(j[@"attributes"]); if(!S(j[@"id"])||!a) return nil;
    MRManga *m=[MRManga new]; m.ident=j[@"id"];
    m.title=pick(a[@"title"],@[@"en",@"pt-br",@"ja-ro"])?:@"?";
    NSString *desc=pick(a[@"description"],MRIsPT()?@[@"pt-br",@"pt",@"en"]:@[@"en",@"pt-br"])?:@"";
    NSRange cut=[desc rangeOfString:@"\n---"]; if(cut.length) desc=[desc substringToIndex:cut.location];
    m.desc=[desc stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    m.status=S(a[@"status"]); m.originalLang=S(a[@"originalLanguage"]);
    NSMutableArray *ls=[NSMutableArray array]; for(id l in A(a[@"availableTranslatedLanguages"])) if(S(l)) [ls addObject:l]; m.langs=ls;
    for(id t in A(a[@"tags"])) if([S(D(D(D(t)[@"attributes"])[@"name"])[@"en"]) isEqualToString:@"Long Strip"]) m.longStrip=YES;
    NSMutableArray *au=[NSMutableArray array];
    for(id r in A(j[@"relationships"])){
        NSString *type=S(D(r)[@"type"]); NSDictionary *ra=D(D(r)[@"attributes"]);
        if([type isEqualToString:@"cover_art"]) m.coverFile=S(ra[@"fileName"]);
        else if([type isEqualToString:@"author"]&&S(ra[@"name"])) [au addObject:ra[@"name"]];
    }
    m.author=[au componentsJoinedByString:@", "];
    return m;
}
+ (MRChapter *)parseChapter:(id)j manga:(NSString *)ident{
    j=D(j); NSDictionary *a=D(j[@"attributes"]); if(!S(j[@"id"])||!a) return nil;
    MRChapter *c=[MRChapter new]; c.kind=@"md"; c.ident=j[@"id"]; c.mangaId=ident;
    c.number=S(a[@"chapter"]); c.volume=S(a[@"volume"]); c.title=S(a[@"title"]); c.lang=S(a[@"translatedLanguage"]);
    c.readableAt=S(a[@"readableAt"]); c.pages=[MRObj(a[@"pages"],[NSNumber class]) integerValue];
    c.externalURL = c.pages==0 ? S(a[@"externalUrl"]) : nil;
    NSMutableArray *g=[NSMutableArray array];
    for(id r in A(j[@"relationships"])) if([S(D(r)[@"type"]) isEqualToString:@"scanlation_group"]){ NSString *n=S(D(D(r)[@"attributes"])[@"name"]); if(n) [g addObject:n]; }
    c.group=g.count?[g componentsJoinedByString:@" & "]:nil;
    if(c.pages==0&&!c.externalURL.length) return nil;
    return c;
}
+ (MRRequest *)search:(NSString *)text order:(NSString *)order offset:(NSInteger)off done:(void(^)(NSArray *,NSInteger,NSError *))done{
    NSMutableString *u=[NSMutableString stringWithFormat:@"%@/manga?limit=30&offset=%ld&includes[]=cover_art&includes[]=author&contentRating[]=safe&contentRating[]=suggestive&hasAvailableChapters=true",API,(long)off];
    if(text.length) [u appendFormat:@"&title=%@",MREnc(text)];
    [u appendFormat:@"&order[%@]=desc",order];
    [u appendString:langQ(@"availableTranslatedLanguage",[MRStore shared].chapterLangs)];
    return [[MRHTTP shared] get:[self fix:u] priority:50 done:^(MRResponse *r){
        NSDictionary *j=D([r json]); NSArray *data=A(j[@"data"]);
        if(r.error||!data){ done(nil,0,r.error?:MRError(T(@"MangaDex sent an answer the app doesn't understand.",@"O MangaDex enviou uma resposta que o app não entende."))); return; }
        NSMutableArray *o=[NSMutableArray array]; for(id d in data){ MRManga *m=[self parseManga:d]; if(m) [o addObject:m]; }
        done(o,[MRObj(j[@"total"],[NSNumber class]) integerValue],nil);
    }];
}
+ (NSString *)fix:(NSString *)u{ return [[u stringByReplacingOccurrencesOfString:@"[" withString:@"%5B"] stringByReplacingOccurrencesOfString:@"]" withString:@"%5D"]; }
+ (void)manga:(NSString *)ident done:(void(^)(MRManga *,NSError *))done{
    [[MRHTTP shared] get:[self fix:[NSString stringWithFormat:@"%@/manga/%@?includes[]=cover_art&includes[]=author",API,MREnc(ident)]] priority:50 done:^(MRResponse *r){
        MRManga *m=r.error?nil:[self parseManga:D([r json])[@"data"]]; done(m,m?nil:(r.error?:MRError(T(@"Not found.",@"Não encontrado."))));
    }];
}
+ (void)feed:(NSString *)ident query:(NSString *)q done:(void(^)(NSArray *,NSInteger rawCount,NSInteger total,NSError *))done{
    NSString *u=[NSString stringWithFormat:@"%@/manga/%@/feed?includes[]=scanlation_group&contentRating[]=safe&contentRating[]=suggestive&contentRating[]=erotica%@",API,MREnc(ident),q];
    [[MRHTTP shared] get:[self fix:u] priority:40 done:^(MRResponse *r){
        NSDictionary *j=D([r json]); NSArray *data=A(j[@"data"]);
        if(r.error||!data){ done(nil,0,0,r.error?:MRError(T(@"MangaDex sent an answer the app doesn't understand.",@"O MangaDex enviou uma resposta que o app não entende."))); return; }
        NSMutableArray *o=[NSMutableArray array]; for(id d in data){ MRChapter *c=[self parseChapter:d manga:ident]; if(c) [o addObject:c]; }
        done(o,(NSInteger)data.count,[MRObj(j[@"total"],[NSNumber class]) integerValue],nil);
    }];
}
+ (void)chaptersOf:(NSString *)ident langs:(NSArray *)langs done:(void(^)(NSArray *,NSError *))done{ [self more:ident langs:langs offset:0 acc:[NSMutableArray array] done:done]; }
+ (void)more:(NSString *)ident langs:(NSArray *)langs offset:(NSInteger)off acc:(NSMutableArray *)acc done:(void(^)(NSArray *,NSError *))done{
    NSString *q=[NSString stringWithFormat:@"&limit=500&offset=%ld&order[chapter]=asc%@",(long)off,langQ(@"translatedLanguage",langs)];
    [self feed:ident query:q done:^(NSArray *c,NSInteger raw,NSInteger total,NSError *e){
        if(e){ done(nil,e); return; }
        [acc addObjectsFromArray:c]; NSInteger next=off+raw;
        if(raw>0&&next<total&&next+500<=10000) [self more:ident langs:langs offset:next acc:acc done:done]; else done(MRSortChapters(acc),nil);
    }];
}
+ (void)latestOf:(NSString *)ident langs:(NSArray *)langs done:(void(^)(NSArray *,NSError *))done{
    [self feed:ident query:[NSString stringWithFormat:@"&limit=50&order[readableAt]=desc%@",langQ(@"translatedLanguage",langs)] done:^(NSArray *c,NSInteger raw,NSInteger total,NSError *e){ done(c,e); }];
}
@end
