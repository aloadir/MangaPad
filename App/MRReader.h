#import <UIKit/UIKit.h>
#import "MRCore.h"
@interface MRReaderVC : UIViewController
// chapters in reading order. seriesKey groups the reading mode and library position.
+ (void)open:(NSArray *)chapters at:(NSInteger)i series:(NSString *)seriesKey title:(NSString *)title longStrip:(BOOL)ls from:(UIViewController *)vc;
// loose images of a folder, opened at one of them
+ (void)openImagesIn:(NSString *)folder at:(NSInteger)image from:(UIViewController *)vc;
@end
