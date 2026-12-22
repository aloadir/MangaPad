#import "MRHTTP.h"
BOOL MRIsImageData(NSData *d);
// Gives the raw image data of each page of one chapter. Main thread in, main thread out.
@interface MRProvider : NSObject
@property(nonatomic) NSInteger count;
@property(nonatomic) BOOL drawsPages;                    // YES: ask -drawPage: for the picture instead of decoding data (PDF)
- (id)drawPage:(NSInteger)i w:(double)mw h:(double)mh pixels:(double)mp;   // UIImage; any one thread
@property(nonatomic) NSInteger priority;                 // network priority for page requests
+ (MRProvider *)providerFor:(MRChapter *)c;
+ (MRProvider *)onlineProviderFor:(MRChapter *)c saver:(BOOL)saver;   // MangaDex, ignoring downloads
- (void)prepare:(void(^)(NSError *e))done;
- (void)page:(NSInteger)i done:(void(^)(NSData *d,NSError *e))done;
- (void)cancel;
@end
NSString *MRDownloadDirFor(NSString *mangaId, NSString *chapterId);
BOOL MRIsDownloaded(NSString *chapterId);
