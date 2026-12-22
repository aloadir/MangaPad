#import <UIKit/UIKit.h>
#import "MRCore.h"
// Decodes JPEG/PNG/GIF/BMP/WebP straight to the size needed. maxH = 0 means "no height limit". Any thread.
UIImage *MRDecode(NSData *d, CGFloat maxW, CGFloat maxH, CGFloat maxPixels);
UIImage *MRDecodeUnrotated(NSData *d, CGFloat maxW, CGFloat maxH, CGFloat maxPixels);   // ignores the camera rotation tag, as PDFs do
// Cover thumbnail with loading, memory and disk cache.
@interface MRCoverView : UIImageView
- (void)setURL:(NSString *)url keep:(BOOL)keep;      // keep: store it permanently (library covers)
- (void)setLocalPath:(NSString *)path;               // first page of a CBZ or of the first item in a folder
@end
