#import <UIKit/UIKit.h>
#import "MRProvider.h"
UIImage *MRPDFCover(NSString *path);
// Pages of a PDF, drawn straight to the size the reader needs.
@interface MRPDFProvider : MRProvider
- (instancetype)initWithPath:(NSString *)p;
@end
