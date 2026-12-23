#import <UIKit/UIKit.h>
#import "MRCore.h"
#import "MRStore.h"
#import "MRHTTP.h"
#import "MRMangaDex.h"
#import "MRProvider.h"
#import "MRDownloader.h"
#import "MRImage.h"
#import "MRReader.h"
#import "MRGroups.h"
UIColor *MRAccent(void);
// Colours of the chosen theme: light, dark gray or black.
BOOL MRIsDark(void);
UIColor *MRBg(void), *MRGroupBg(void), *MRCellBg(void), *MRText(void), *MRSub(void), *MRFaint(void), *MRSep(void), *MRPress(void);
// Table screen that follows the theme.
@interface MRTableVC : UITableViewController @end
@interface MRServerVC : UIViewController @end
void MRAlert(UIViewController *vc, NSString *title, NSString *msg);
void MRSheet(UIViewController *vc, UIView *src, CGRect rect, NSString *title, NSArray *items);  // items: @[title, block, @YES if destructive]
UILabel *MREmptyLabel(NSString *t);
void MRAskDelete(UIViewController *vc, NSDictionary *entry, void(^after)(void));      // asks first
NSString *MRSize(unsigned long long b);
// Opens any chapter with its neighbours, so "next chapter" works from everywhere.
void MROpenChapter(MRChapter *c, UIViewController *from);
@interface MRGridCell : UICollectionViewCell
@property(nonatomic,strong) MRCoverView *cover; @property(nonatomic,strong) UILabel *title,*sub,*badge;
@end
UICollectionViewFlowLayout *MRGridLayout(void);
void MRFitGrid(UICollectionView *cv);
@interface MRLibraryVC : UICollectionViewController @end
// Page of one group: its files with covers, and where you left off.
@interface MRGroupVC : UICollectionViewController
- (instancetype)initWithPath:(NSString *)path;
@end
// Checklist of ungrouped files. group = folder to add to, or nil to ask for one.
@interface MRPickVC : MRTableVC
- (instancetype)initWithGroup:(NSString *)path;
@end
NSArray *MRFolderItems(NSString *root);
void MRFillFileCell(MRGridCell *c, NSDictionary *item);
void MRAskGroup(UIViewController *vc, NSArray *paths, void(^done)(void));
void MRAskRenameGroup(UIViewController *vc, NSString *path, void(^done)(NSString *newPath));
void MRAskUngroup(UIViewController *vc, NSString *path, void(^done)(void));
@interface MRSearchVC : UICollectionViewController @end
@interface MRSourceSearchVC : MRTableVC @end
void MROpenSourceURL(NSString *url, NSString *title, UIViewController *from);
@interface MRDetailVC : MRTableVC
- (instancetype)initWithManga:(MRManga *)m;
@end
@interface MRFilesVC : MRTableVC @end
@interface MRBrowserVC : MRTableVC
- (instancetype)initWithKind:(NSString *)kind path:(NSString *)path title:(NSString *)t;   // local | icloud
@end
@interface MRUpdatesVC : MRTableVC @end
@interface MRDownloadsVC : MRTableVC @end
@interface MRSettingsVC : MRTableVC @end
@interface MRLangsVC : MRTableVC @end
// Lists a local folder: dictionaries with name, path, type (dir | cbz for any book incl. PDF | cloud | image), size, date. *images = loose images inside.
NSArray *MRListLocal(NSString *path, NSInteger *images);
void MRRebuildUI(void);
