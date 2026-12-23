#import "MRCore.h"
#import "MRStore.h"
static volatile BOOL gPT;            // plain flag so any thread can read it
BOOL MRIsPT(void){ return gPT; }
void MRSetPT(BOOL pt){ gPT=pt; }
void MREnsureDir(NSString *p){ [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:NULL]; }
NSString *MRBaseDir(void){
    static NSString *d; static dispatch_once_t once;
    dispatch_once(&once, ^{
        const char *env = getenv("MANGAPAD_BASE");
        NSString *docs = env ? @(env) : [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
        d = [[docs stringByAppendingPathComponent:@"MangaPad"] copy];
        MREnsureDir(d);
    });
    return d;
}
static NSString *sub(NSString *n){ NSString *p=[MRBaseDir() stringByAppendingPathComponent:n]; MREnsureDir(p); return p; }
NSString *MRMangaDir(void){ return sub(@"Manga"); }
NSString *MRDownloadsDir(void){ return sub(@"Downloads"); }
NSString *MRCacheDir(void){ return sub(@".cache"); }
NSString *MRICloudDir(void){
    return @"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs";
}
NSString *MRSafeName(NSString *s){
    NSMutableString *m=[NSMutableString string];
    for(NSUInteger i=0;i<s.length && i<400;i++){ unichar c=[s characterAtIndex:i]; [m appendFormat:@"%C",(unichar)((c<32||c=='/'||c==':'||c=='\\')?'_':c)]; }
    while([m hasPrefix:@"."]) [m deleteCharactersInRange:NSMakeRange(0,1)];
    if(m.length>180){       // shorten the name, never the extension
        NSString *e=m.pathExtension; if(e.length>8) e=@""; NSRange cut=[m rangeOfComposedCharacterSequenceAtIndex:170-e.length];
        NSString *b=[m substringToIndex:cut.location]; return e.length?[b stringByAppendingPathExtension:e]:b;
    }
    return m.length?m:@"file";
}
unsigned long long MRDirSize(NSString *path){
    unsigned long long t=0; NSFileManager *fm=[NSFileManager defaultManager];
    NSDirectoryEnumerator *en=[fm enumeratorAtPath:path];
    while([en nextObject]) t+=[[en fileAttributes] fileSize];
    return t;
}
void MRTrimCache(unsigned long long limit){
    NSFileManager *fm=[NSFileManager defaultManager]; NSString *root=MRCacheDir();
    NSMutableArray *files=[NSMutableArray array]; unsigned long long total=0;
    NSDirectoryEnumerator *en=[fm enumeratorAtPath:root]; NSString *n;
    while((n=[en nextObject])){
        NSDictionary *a=[en fileAttributes];
        if(![[a fileType] isEqualToString:NSFileTypeRegular]) continue;
        total+=[a fileSize];
        [files addObject:@[[a fileModificationDate]?:[NSDate distantPast], @([a fileSize]), [root stringByAppendingPathComponent:n]]];
    }
    if(total<=limit) return;
    [files sortUsingComparator:^NSComparisonResult(NSArray *a,NSArray *b){ return [(NSDate*)a[0] compare:b[0]]; }];
    for(NSArray *f in files){
        if(total<=limit*3/4) break;
        if([fm removeItemAtPath:f[2] error:NULL]) total-=[f[1] unsignedLongLongValue];
    }
}
id MRObj(id v, Class c){ return [v isKindOfClass:c]?v:nil; }
NSError *MRError(NSString *m){ return [NSError errorWithDomain:@"MangaPad" code:1 userInfo:@{NSLocalizedDescriptionKey:m?:@"Error"}]; }
static NSArray *langTable(void){
    static NSArray *t; static dispatch_once_t once;
    dispatch_once(&once, ^{ t=@[@[@"pt-br",@"Português (Brasil)"],@[@"en",@"English"],@[@"es-la",@"Español (Latinoamérica)"],@[@"es",@"Español (España)"],
        @[@"pt",@"Português (Portugal)"],@[@"ja",@"日本語"],@[@"fr",@"Français"],@[@"it",@"Italiano"],@[@"de",@"Deutsch"],@[@"ru",@"Русский"],@[@"pl",@"Polski"],
        @[@"tr",@"Türkçe"],@[@"id",@"Bahasa Indonesia"],@[@"vi",@"Tiếng Việt"],@[@"ko",@"한국어"],@[@"zh",@"简体中文"],@[@"zh-hk",@"繁體中文"],@[@"uk",@"Українська"],@[@"ar",@"العربية"]]; });
    return t;
}
NSArray *MRAllLangs(void){ return [langTable() valueForKey:@"firstObject"]; }
NSString *MRLangName(NSString *c){ for(NSArray *p in langTable()) if([p[0] isEqualToString:c]) return p[1]; return c?:@"?"; }
BOOL MRIsOnlineKind(NSString *kind){ return [kind isEqualToString:@"md"]||[kind isEqualToString:@"mf"]; }
NSString *MRSourceName(NSString *k){ return [k isEqualToString:@"mf"]?@"MangaFire":@"MangaDex"; }
NSString *MRSearchSource(NSInteger seg){ return seg==1?@"md":seg==2?@"mf":nil; }
NSInteger MRSearchSegment(NSString *src){ return [src isEqualToString:@"mf"]?2:[src isEqualToString:@"md"]?1:0; }
BOOL MRIsImageName(NSString *n){
    NSString *l=n.lastPathComponent; if([l hasPrefix:@"."] || [n rangeOfString:@"__MACOSX"].length) return NO;
    return [@[@"jpg",@"jpeg",@"jfif",@"png",@"gif",@"webp",@"bmp",@"tif",@"tiff"] containsObject:l.pathExtension.lowercaseString];
}
BOOL MRIsArchiveName(NSString *n){ return ![n.lastPathComponent hasPrefix:@"."] && [@[@"cbz",@"zip"] containsObject:n.pathExtension.lowercaseString]; }
BOOL MRIsPDFName(NSString *n){ return ![n.lastPathComponent hasPrefix:@"."] && [n.pathExtension.lowercaseString isEqualToString:@"pdf"]; }
BOOL MRIsBookName(NSString *n){ return MRIsArchiveName(n)||MRIsPDFName(n); }
NSString *MRHashKey(NSString *s){
    unsigned long long a=1469598103934665603ULL, b=0x9E3779B97F4A7C15ULL; const char *p=s.UTF8String?:"";
    for(;*p;p++){ a=(a^(unsigned char)*p)*1099511628211ULL; b=(b+(unsigned char)*p)*0xD6E8FEB86659FD93ULL; b^=b>>32; }
    return [NSString stringWithFormat:@"%016llx%016llx",a,b];
}

@implementation MRChapter
- (NSString *)key{ return [NSString stringWithFormat:@"%@:%@",_kind,_ident]; }
- (NSString *)displayTitle{
    if(!MRIsOnlineKind(_kind)) return _title.length?_title:_ident.lastPathComponent.stringByDeletingPathExtension;
    NSMutableString *s=[NSMutableString string];
    if(_volume.length) [s appendFormat:@"Vol. %@ ",_volume];
    if(_number.length) [s appendFormat:T(@"Ch. %@",@"Cap. %@"),_number]; else if(!_title.length) [s appendString:@"Oneshot"];
    if(_title.length) [s appendFormat:@"%@%@",s.length?@" - ":@"",_title];
    return s;
}
- (NSDictionary *)toDict{
    NSMutableDictionary *d=[NSMutableDictionary dictionary];
    for(NSString *k in @[@"kind",@"ident",@"mangaId",@"number",@"volume",@"title",@"lang",@"group",@"readableAt",@"externalURL"]){ id v=[self valueForKey:k]; if(v) d[k]=v; }
    d[@"pages"]=@(_pages); return d;
}
+ (MRChapter *)fromDict:(NSDictionary *)d{
    d=MRObj(d,[NSDictionary class]); if(!d) return nil;
    MRChapter *c=[MRChapter new];
    for(NSString *k in @[@"kind",@"ident",@"mangaId",@"number",@"volume",@"title",@"lang",@"group",@"readableAt",@"externalURL"]){ id v=MRObj(d[k],[NSString class]); if(v) [c setValue:v forKey:k]; }
    c.pages=[MRObj(d[@"pages"],[NSNumber class]) integerValue];
    return (c.kind&&c.ident)?c:nil;
}
@end
@implementation MRManga
- (NSString *)coverURL:(NSInteger)size{
    if(_coverURLString.length) return _coverURLString;
    if(!_coverFile.length) return nil;
    return [NSString stringWithFormat:@"https://uploads.mangadex.org/covers/%@/%@.%ld.jpg",_ident,_coverFile,(long)size];
}
- (NSDictionary *)toDict{
    NSMutableDictionary *d=[NSMutableDictionary dictionary];
    for(NSString *k in @[@"ident",@"title",@"author",@"desc",@"status",@"coverFile",@"originalLang",@"source",@"coverURLString",@"langs"]){ id v=[self valueForKey:k]; if(v) d[k]=v; }
    d[@"longStrip"]=@(_longStrip); return d;
}
+ (MRManga *)fromDict:(NSDictionary *)d{
    d=MRObj(d,[NSDictionary class]); if(!d) return nil;
    MRManga *m=[MRManga new];
    for(NSString *k in @[@"ident",@"title",@"author",@"desc",@"status",@"coverFile",@"originalLang",@"source",@"coverURLString"]){ id v=MRObj(d[k],[NSString class]); if(v) [m setValue:v forKey:k]; }
    m.langs=MRObj(d[@"langs"],[NSArray class])?:@[]; m.longStrip=[MRObj(d[@"longStrip"],[NSNumber class]) boolValue];
    return m.ident?m:nil;
}
@end

NSArray *MRSortChapters(NSArray *ch){
    return [ch sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(MRChapter *a, MRChapter *b){
        BOOL na=a.number.length>0, nb=b.number.length>0;
        if(na!=nb) return na?NSOrderedDescending:NSOrderedAscending;       // no number (oneshots) first
        if(na){
            // Series that restart numbering in each volume need the volume first; others don't always tag volumes.
            double x=a.number.doubleValue, y=b.number.doubleValue;
            if(x!=y) return x<y?NSOrderedAscending:NSOrderedDescending;
        }
        return [a.readableAt?:@"" compare:b.readableAt?:@""];
    }];
}
static BOOL sameCh(MRChapter *a, MRChapter *b){
    if(!MRIsOnlineKind(a.kind)||![a.kind isEqualToString:b.kind]) return NO;
    if(!a.number.length || !b.number.length) return NO;
    if(![a.number isEqualToString:b.number]) return NO;
    return !a.volume.length || !b.volume.length || [a.volume isEqualToString:b.volume];
}
NSInteger MRNextChapterIndex(NSArray *chs, NSInteger i, NSInteger dir){
    NSInteger n=(NSInteger)chs.count; if(i<0||i>=n) return NSNotFound;
    MRChapter *cur=chs[i]; NSInteger j=i+dir;
    while(j>=0&&j<n&&(sameCh(cur,chs[j]) || [chs[j] externalURL].length)) j+=dir;
    if(j<0||j>=n) return NSNotFound;
    MRChapter *first=chs[j]; NSInteger best=j, score=-1;
    for(NSInteger k=j;k>=0&&k<n;k+=dir){
        MRChapter *c=chs[k];
        if(k!=j && !sameCh(first,c)) break;
        if(c.externalURL.length) continue;
        NSInteger s=([c.lang?:@"" isEqualToString:cur.lang?:@""]?2:0)+([c.group?:@"" isEqualToString:cur.group?:@""]?1:0);
        if(s>score){ score=s; best=k; }
    }
    return best;
}
NSArray *MRBuildSpreads(NSInteger count, NSSet *wide, BOOL twoUp, BOOL coverAlone){ return MRBuildSpreadsWithBlanks(count,wide,twoUp,coverAlone,nil); }
NSArray *MRBuildSpreadsWithBlanks(NSInteger count, NSSet *wide, BOOL twoUp, BOOL coverAlone, NSSet *blanks){
    NSMutableArray *seq=[NSMutableArray array],*out=[NSMutableArray array];
    for(NSInteger i=0;i<count;i++){ if(twoUp&&[blanks containsObject:@(i)]) [seq addObject:@(-(i+1))]; [seq addObject:@(i)]; }
    for(NSUInteger k=0;k<seq.count;){
        NSNumber *a=seq[k],*b=k+1<seq.count?seq[k+1]:nil;
        if(twoUp&&b&&![wide containsObject:a]&&![wide containsObject:b]&&!(coverAlone&&k==0&&a.integerValue==0)){ [out addObject:@[a,b]]; k+=2; }
        else { if(a.integerValue>=0) [out addObject:@[a]]; k++; }       // an empty page never fills the screen alone
    }
    return out;
}
