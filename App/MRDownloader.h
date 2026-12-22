#import "MRCore.h"
extern NSString *const MRDownloadsChanged;
@interface MRDownloader : NSObject
+ (MRDownloader *)shared;
- (void)add:(NSArray *)chapters title:(NSString *)mangaTitle;
- (void)remove:(NSArray *)chapterIds;                   // cancels or deletes
- (BOOL)isDone:(NSString *)chapterId;
- (NSNumber *)progressOf:(NSString *)chapterId;         // nil if not queued; 0..1
- (NSArray *)queue;                                     // dicts {c, title}
- (NSArray *)failed;                                    // dicts {c, title, error}
- (NSArray *)mangaFolders;                              // dicts {id, title, count}
- (void)removeManga:(NSString *)mangaId;
- (void)retryFailed;
@end
@interface MRUpdater : NSObject
+ (MRUpdater *)shared;
@property(nonatomic,readonly) BOOL running;
@property(nonatomic,readonly) NSString *status;
- (void)check;
- (void)checkIfDue;
@end
extern NSString *const MRUpdaterChanged;
