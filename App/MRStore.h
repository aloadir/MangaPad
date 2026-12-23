#import "MRCore.h"
// Everything the app remembers: settings, library, reading progress, updates. Main thread only.
extern NSString *const MRStoreChanged;
@interface MRStore : NSObject
+ (MRStore *)shared;
- (void)saveSoon;
- (void)saveNow;
// settings
@property(nonatomic,copy) NSString *uiLang;           // en | pt
@property(nonatomic,copy) NSArray *chapterLangs;
@property(nonatomic,copy) NSString *readMode;         // rtl | ltr | vertical
@property(nonatomic) BOOL twoUp, dataSaver, autoCheck, keepAwake;
@property(nonatomic) NSInteger theme;                 // 0 light, 1 dark gray, 2 black
@property(nonatomic,copy) NSString *searchSource;     // nil = all sources, or md | mf
// keeps library, progress and recents right when files are renamed or deleted
- (void)pathMoved:(NSString *)from to:(NSString *)to;
- (void)pathRemoved:(NSString *)path;
// library: dictionaries with key, kind (md|mf|dir), title, path, manga (dict), coverPath, addedAt, readAt, lastKey, lastTitle, watermark, fresh
- (NSArray *)library;
- (NSMutableDictionary *)itemForKey:(NSString *)key;
- (void)addItem:(NSDictionary *)item;
- (void)removeItem:(NSString *)key;
// per-series reader mode
- (NSString *)modeForSeries:(NSString *)key;
- (void)setMode:(NSString *)m forSeries:(NSString *)key;
// two-page view of one file: where empty pages were added, and whether the first page stands alone
- (NSSet *)blanksFor:(NSString *)chapterKey;
- (BOOL)coverAloneFor:(NSString *)chapterKey;
- (void)setBlanks:(NSSet *)b coverAlone:(BOOL)c forChapter:(NSString *)chapterKey;
// progress
- (NSDictionary *)progressFor:(NSString *)chapterKey; // p (page), c (count), r (read), t (time)
- (void)setPage:(NSInteger)p of:(NSInteger)count forChapter:(NSString *)key;
- (void)setRead:(BOOL)r forChapters:(NSArray *)keys;
- (BOOL)isRead:(NSString *)chapterKey;
- (void)touchSeries:(NSString *)key chapter:(MRChapter *)c;
- (NSDictionary *)seen:(NSString *)seriesKey;           // t (time), title (last chapter)
- (void)addRecent:(MRChapter *)c;
- (NSArray *)recents;                                  // chapter dicts, newest first
// updates: dictionaries with manga, title, chapter, t
- (NSArray *)updates;
- (void)addUpdates:(NSArray *)u;
- (void)clearUpdates;
@property(nonatomic) double lastCheck;
@property(nonatomic) NSInteger unseenUpdates;
// cached chapter lists for offline use, one file per source and series ([Lists]/md_<id>.json)
- (NSArray *)cachedChapters:(NSString *)m forSource:(NSString *)src;
- (void)cacheChapters:(NSArray *)ch forManga:(NSString *)m source:(NSString *)src;
@end