#import "MRHTTP.h"

@interface MRWebManga : NSObject
@property(nonatomic,copy) NSString *sourceID;
@property(nonatomic,copy) NSString *sourceName;
@property(nonatomic,copy) NSString *title;
@property(nonatomic,copy) NSString *url;
@property(nonatomic,copy) NSString *coverURL;
@property(nonatomic,copy) NSString *subtitle;
@property(nonatomic) BOOL shortcut;
@end

NSArray *MRWebSourceIDs(void);
NSString *MRWebSourceName(NSString *sourceID);
NSString *MRWebSourceHomeURL(NSString *sourceID);
NSString *MRWebSourceSearchURL(NSString *sourceID, NSString *query);
MRRequest *MRWebSourceSearch(NSString *sourceID, NSString *query, void (^done)(NSArray *results, NSError *error));
