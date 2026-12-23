#import "MRHTTP.h"
// MangaFire (mangafire.to), an indie manga reading site. The app talks to the same internal JSON
// API (mangafire.to/api/...) that the site's own web app uses. The API is unofficial and has no
// stable schema: every parser below accepts several spellings of each field and turns with a
// readable error rather than crash if the shape changes.
@interface MRMangaFire : NSObject
// Search or browse titles. "off" is a running offset for pagination; the total that comes back
// is off+count+1 while more pages exist, off+count on the last page.
+ (MRRequest *)search:(NSString *)text offset:(NSInteger)off done:(void(^)(NSArray *manga, NSInteger total, NSError *e))done;
+ (void)manga:(NSString *)ident done:(void(^)(MRManga *m, NSError *e))done;
// Every chapter in the languages chosen in Settings, ascending in reading order.
+ (void)chaptersOf:(NSString *)ident done:(void(^)(NSArray *chapters, NSError *e))done;
// Absolute image URLs of the pages of one chapter.
+ (void)pagesOf:(MRChapter *)c done:(void(^)(NSArray *urls, NSError *e))done;
+ (MRManga *)parseManga:(id)j;
+ (MRChapter *)parseChapter:(id)j manga:(NSString *)ident;
@end
