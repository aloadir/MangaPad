#import "MRHTTP.h"
@interface MRMangaDex : NSObject
// order: relevance | followedCount | latestUploadedChapter
+ (MRRequest *)search:(NSString *)text order:(NSString *)order offset:(NSInteger)off done:(void(^)(NSArray *manga, NSInteger total, NSError *e))done;
+ (void)manga:(NSString *)ident done:(void(^)(MRManga *m, NSError *e))done;
// Every chapter in the chosen languages, ascending. Follows pagination.
+ (void)chaptersOf:(NSString *)ident langs:(NSArray *)langs done:(void(^)(NSArray *chapters, NSError *e))done;
// The newest chapters by release date (one request), used to look for updates.
+ (void)latestOf:(NSString *)ident langs:(NSArray *)langs done:(void(^)(NSArray *chapters, NSError *e))done;
+ (MRManga *)parseManga:(id)j;
+ (MRChapter *)parseChapter:(id)j manga:(NSString *)ident;
@end
