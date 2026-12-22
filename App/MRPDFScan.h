#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
// Scanned books are usually one JPEG per page. If this page shows nothing but one JPEG filling it, returns that JPEG;
// decoding it directly is several times faster than drawing the page. Returns nil whenever there is any doubt.
NSData *MRPDFPageJPEG(CGPDFPageRef page, CGRect box);
