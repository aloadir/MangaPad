#import <Foundation/Foundation.h>
#define T(en,pt) (MRIsPT() ? (pt) : (en))
BOOL MRIsPT(void);
void MRSetPT(BOOL pt);
#define MR_VERSION @"1.3.0"
// ---- folders
NSString *MRBaseDir(void);        // /var/mobile/Documents/MangaPad
NSString *MRMangaDir(void);       // CBZ files the user copies over
NSString *MRDownloadsDir(void);   // chapters downloaded from online sources
NSString *MRCacheDir(void);
NSString *MRICloudDir(void);
void MREnsureDir(NSString *path);
NSString *MRSafeName(NSString *s);
unsigned long long MRDirSize(NSString *path);
void MRTrimCache(unsigned long long limit);     // call off the main thread
id MRObj(id value, Class cls);                  // value if it is a cls, else nil (JSON guards)
NSError *MRError(NSString *msg);
NSString *MRLangName(NSString *code);
NSArray *MRAllLangs(void);
BOOL MRIsImageName(NSString *n);
BOOL MRIsArchiveName(NSString *n);              // cbz, zip
BOOL MRIsPDFName(NSString *n);
BOOL MRIsBookName(NSString *n);                 // anything read as one file: cbz, zip, pdf
NSString *MRHashKey(NSString *s);               // short filesystem-safe key
BOOL MRIsOnlineKind(NSString *kind);            // online sources the reader can stream: "md" (MangaDex), "mf" (MangaFire)
NSString *MRSourceName(NSString *kind);         // MangaDex | MangaFire
NSString *MRSearchSource(NSInteger seg);        // search segment 0|1|2 -> nil | md | mf (nil = all)
NSInteger MRSearchSegment(NSString *src);       // inverse, source may be nil (all)

// ---- models
@interface MRChapter : NSObject
@property(nonatomic,copy) NSString *kind;       // md | mf | file | dir
@property(nonatomic,copy) NSString *ident;      // source id or path
@property(nonatomic,copy) NSString *mangaId, *number, *volume, *title, *lang, *group, *readableAt, *externalURL;
@property(nonatomic) NSInteger pages;
- (NSString *)key;
- (NSString *)displayTitle;
- (NSDictionary *)toDict;
+ (MRChapter *)fromDict:(NSDictionary *)d;
@end
@interface MRManga : NSObject
@property(nonatomic,copy) NSString *ident, *title, *author, *desc, *status, *coverFile, *originalLang;
@property(nonatomic,copy) NSString *source;            // online source: md | mf (nil in older saved items means md)
@property(nonatomic,copy) NSString *coverURLString;    // absolute cover URL, when it can't be built from coverFile
@property(nonatomic,copy) NSArray *langs;
@property(nonatomic) BOOL longStrip;
- (NSString *)coverURL:(NSInteger)size;         // 256 or 512; ignored by sources that send an absolute coverURL
- (NSDictionary *)toDict;
+ (MRManga *)fromDict:(NSDictionary *)d;
@end
// Next (dir=1) or previous (dir=-1) chapter in reading order; skips the same chapter from another
// group or language, and prefers the same language, then the same group.
NSInteger MRNextChapterIndex(NSArray *chapters, NSInteger i, NSInteger dir);
NSArray *MRSortChapters(NSArray *chapters);     // ascending reading order
// Page groups shown together. wide = NSSet of page numbers that are double-page images.
NSArray *MRBuildSpreads(NSInteger count, NSSet *wide, BOOL twoUp, BOOL coverAlone);
// blanks = page numbers with an empty page added before them. In the result, -(n+1) stands for the empty page before page n.
// Every group holds at least one real page.
NSArray *MRBuildSpreadsWithBlanks(NSInteger count, NSSet *wide, BOOL twoUp, BOOL coverAlone, NSSet *blanks);
