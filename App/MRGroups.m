#import "MRGroups.h"
#import "MRStore.h"
#include <stdio.h>
#include <errno.h>
#include <string.h>
static NSString *swap(NSString *s,NSString *re,NSString *with){ NSRegularExpression *r=[NSRegularExpression regularExpressionWithPattern:re options:NSRegularExpressionCaseInsensitive error:NULL]; return r?[r stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0,s.length) withTemplate:with]:s; }
NSString *MRSeriesName(NSString *file){
    NSString *s=[file.lastPathComponent.stringByDeletingPathExtension precomposedStringWithCanonicalMapping]; s=[s stringByReplacingOccurrencesOfString:@"_" withString:@" "]; if([s rangeOfString:@" "].length==0) s=[s stringByReplacingOccurrencesOfString:@"." withString:@" "];
    s=swap(s,@"\\[[^\\]]*\\]|\\([^)]*\\)|\\{[^}]*\\}",@" ");                       // [group], (year)
    // from the volume or chapter mark on: "v03", "Vol. 3", "Capítulo 12", "#5", "n° 4"
    s=swap(s,@"(^|[\\s,.:\\-\\u2013\\u2014])(volumes?|vols?|v|tomos?|t|cap[ií]tulos?|caps?|chapters?|chap|ch|c|edi[cç][aã]o|ed|issue|parte?|livro|book|n[º°o]?)[\\s.]*[0-9]+.*$",@"");
    s=swap(s,@"\\s*#\\s*[0-9]+.*$",@"");
    s=swap(s,@"(^|[\\s\\-\\u2013\\u2014]+)[0-9]{1,4}([.,][0-9]+)?(\\s*[\\-\\u2013\\u2014].*)?\\s*$",@"");   // a number at the end, with or without a chapter title
    s=swap(s,@"\\s+",@" "); return [s stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" -–—_,.:"]];
}
static NSString *key(NSString *s){ s=[s stringByFoldingWithOptions:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch locale:nil]; NSMutableString *o=[NSMutableString string]; NSCharacterSet *a=[NSCharacterSet alphanumericCharacterSet]; for(NSUInteger i=0;i<s.length;i++) if([a characterIsMember:[s characterAtIndex:i]]) [o appendFormat:@"%C",[s characterAtIndex:i]]; return o; }
NSArray *MRSuggestGroups(NSArray *files,NSArray *folders){
    NSMutableDictionary *by=[NSMutableDictionary dictionary],*have=[NSMutableDictionary dictionary]; NSMutableArray *order=[NSMutableArray array],*out=[NSMutableArray array];
    for(NSString *f in folders) if(key(f).length&&!have[key(f)]) have[key(f)]=f;
    for(NSString *f in files){ NSString *n=MRSeriesName(f),*k=key(n); if(!k.length) continue; if(!by[k]){ by[k]=[@{@"name":n,@"files":[NSMutableArray array]} mutableCopy]; [order addObject:k]; } [by[k][@"files"] addObject:f]; }
    for(NSString *k in order){ NSDictionary *g=by[k]; if(have[k]) [out addObject:@{@"name":have[k],@"files":g[@"files"]}]; else if([g[@"files"] count]>1) [out addObject:g]; }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){ return [a[@"name"] localizedStandardCompare:b[@"name"]]; }]; return out;
}
NSString *MRSharedName(NSArray *files){ NSString *n=nil,*k=nil; for(NSString *f in files){ NSString *x=MRSeriesName(f); if(!k){ n=x; k=key(x); } else if(![k isEqualToString:key(x)]) return nil; } return n.length?n:nil; }
static NSString *freePath(NSString *p){ NSFileManager *fm=[NSFileManager defaultManager]; NSString *e=p.pathExtension,*b=p.stringByDeletingPathExtension; for(NSInteger k=2;[fm fileExistsAtPath:p];k++) p=[NSString stringWithFormat:@"%@ (%ld)%@%@",b,(long)k,e.length?@".":@"",e]; return p; }
static BOOL move(NSString *from,NSString *to,NSError **e){ if(rename(from.fileSystemRepresentation,to.fileSystemRepresentation)){ if(e) *e=MRError(@(strerror(errno))); return NO; } [[MRStore shared] pathMoved:from to:to]; return YES; }
NSInteger MRMoveInto(NSArray *paths,NSString *folder,NSError **e){
    if(![[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:e]) return 0;
    NSInteger n=0; for(NSString *p in paths){ if([p.stringByDeletingLastPathComponent isEqualToString:folder]||[folder isEqualToString:p]||[folder hasPrefix:[p stringByAppendingString:@"/"]]) continue; if(move(p,freePath([folder stringByAppendingPathComponent:p.lastPathComponent]),e)) n++; } return n;
}
NSString *MRRenameGroup(NSString *path,NSString *name,NSError **e){
    name=MRSafeName([name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]); NSString *to=[path.stringByDeletingLastPathComponent stringByAppendingPathComponent:name]; if([to isEqualToString:path]) return path;
    if([[NSFileManager defaultManager] fileExistsAtPath:to]&&[to caseInsensitiveCompare:path]!=NSOrderedSame){ if(e) *e=MRError(T(@"There is already an item with that name.",@"Já existe um item com esse nome.")); return nil; } return move(path,to,e)?to:nil;
}
BOOL MRUngroup(NSString *path,NSError **e){
    NSFileManager *fm=[NSFileManager defaultManager]; NSString *up=path.stringByDeletingLastPathComponent; BOOL ok=YES;
    for(NSString *n in [fm contentsOfDirectoryAtPath:path error:NULL]) if(![n hasPrefix:@"."]) ok=move([path stringByAppendingPathComponent:n],freePath([up stringByAppendingPathComponent:n]),e)&&ok;
    if(!ok) return NO;
    for(NSString *n in [fm contentsOfDirectoryAtPath:path error:NULL]) if(![n hasPrefix:@"."]) return NO;      // never remove a folder that still holds something
    if(![fm removeItemAtPath:path error:e]) return NO; [[MRStore shared] pathRemoved:path]; return YES;
}
