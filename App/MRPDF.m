#import "MRPDF.h"
#import "MRPDFScan.h"
#import "MRImage.h"
#include <sys/stat.h>
static CGPDFDocumentRef openPDF(NSString *path){
    CGPDFDocumentRef d=CGPDFDocumentCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path]); if(d&&!CGPDFDocumentIsUnlocked(d)) CGPDFDocumentUnlockWithPassword(d,""); return d;
}
static UIImage *drawPage(CGPDFDocumentRef doc,size_t number,CGFloat mw,CGFloat mh,CGFloat mp,BOOL *quick){
    CGPDFPageRef pg=doc?CGPDFDocumentGetPage(doc,number):NULL; if(!pg) return nil;
    CGPDFBox which=kCGPDFCropBox; CGRect box=CGPDFPageGetBoxRect(pg,which); if(CGRectIsEmpty(box)){ which=kCGPDFMediaBox; box=CGPDFPageGetBoxRect(pg,which); } if(CGRectIsEmpty(box)||CGRectIsInfinite(box)) return nil;
    @autoreleasepool{ NSData *j=MRPDFPageJPEG(pg,box); UIImage *q=j?MRDecodeUnrotated(j,mw,mh,mp):nil; if(q){ if(quick) *quick=YES; return q; } }
    CGFloat w=box.size.width,h=box.size.height; if(CGPDFPageGetRotationAngle(pg)%180!=0){ CGFloat t=w; w=h; h=t; }
    CGFloat s=8; if(mw>0) s=MIN(s,mw/w); if(mh>0) s=MIN(s,mh/h); if(mp>0) s=MIN(s,sqrt(mp/(w*h))); size_t pw=(size_t)MAX(1,round(w*s)),ph=(size_t)MAX(1,round(h*s));
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB(); CGContextRef c=CGBitmapContextCreate(NULL,pw,ph,8,0,cs,(CGBitmapInfo)kCGBitmapByteOrder32Little|(CGBitmapInfo)kCGImageAlphaNoneSkipFirst); CGColorSpaceRelease(cs); if(!c) return nil;
    CGContextSetRGBFillColor(c,1,1,1,1); CGContextFillRect(c,CGRectMake(0,0,pw,ph)); CGContextSetInterpolationQuality(c,kCGInterpolationMedium);
    CGContextScaleCTM(c,pw/w,ph/h); CGContextConcatCTM(c,CGPDFPageGetDrawingTransform(pg,which,CGRectMake(0,0,w,h),0,true)); CGContextClipToRect(c,box); CGContextDrawPDFPage(c,pg);
    CGImageRef im=CGBitmapContextCreateImage(c); CGContextRelease(c); UIImage *u=im?[UIImage imageWithCGImage:im]:nil; CGImageRelease(im); return u;
}
UIImage *MRPDFCover(NSString *path){ CGPDFDocumentRef d=openPDF(path); UIImage *i=drawPage(d,1,300,450,0,NULL); CGPDFDocumentRelease(d); return i; }
@implementation MRPDFProvider{ NSString *_path; CGPDFDocumentRef _doc; NSInteger _used; }
- (instancetype)initWithPath:(NSString *)p{ if((self=[super init])){ _path=[p copy]; self.drawsPages=YES; } return self; }
- (void)dealloc{ CGPDFDocumentRelease(_doc); }
- (void)prepare:(void(^)(NSError *))done{
    dispatch_async(dispatch_get_global_queue(0,0),^{
        CGPDFDocumentRef d=openPDF(self->_path); BOOL locked=d&&!CGPDFDocumentIsUnlocked(d); size_t n=d&&!locked?CGPDFDocumentGetNumberOfPages(d):0;
        dispatch_async(dispatch_get_main_queue(),^{
            self->_doc=d; self.count=(NSInteger)n;
            done(n?nil:MRError(locked?T(@"This PDF is protected by a password, so the app can't open it.",@"Este PDF é protegido por senha, e o app não consegue abri-lo."):T(@"This PDF can't be opened. It may be damaged.",@"Não foi possível abrir este PDF. Ele pode estar danificado.")));
        });
    });
}
- (void)page:(NSInteger)i done:(void(^)(NSData *,NSError *))done{ dispatch_async(dispatch_get_main_queue(),^{ if(i>=0&&i<self.count) done([NSData data],nil); else done(nil,MRError(@"?")); }); }
- (NSString *)keepFile:(NSInteger)i w:(double)mw h:(double)mh{
    struct stat st; if(stat(_path.fileSystemRepresentation,&st)) return nil;
    return [MRCacheDir() stringByAppendingPathComponent:[MRHashKey([_path stringByAppendingFormat:@"@%lld-%lld",(long long)st.st_mtime,(long long)st.st_size]) stringByAppendingFormat:@"-pdf-%ld-%.0fx%.0f",(long)i,mw,mh]];
}
- (id)drawPage:(NSInteger)i w:(double)mw h:(double)mh pixels:(double)mp{       // always called from the reader's one drawing queue
    @autoreleasepool{
        // Pages that were slow to draw are kept as pictures, so going back to them is quick, even days later.
        NSString *keep=mp>0?[self keepFile:i w:mw h:mh]:nil; NSData *old=keep?[NSData dataWithContentsOfFile:keep]:nil; UIImage *u=old?MRDecode(old,0,0,0):nil; if(u) return u;
        if(_used>12){ _used=0; CGPDFDocumentRef f=openPDF(_path); if(f){ CGPDFDocumentRelease(_doc); _doc=f; } }   // reopening frees the images iOS keeps for past pages
        BOOL quick=NO; CFAbsoluteTime t=CFAbsoluteTimeGetCurrent(); u=drawPage(_doc,(size_t)i+1,(CGFloat)mw,(CGFloat)mh,(CGFloat)mp,&quick); if(!quick) _used++;
        if(u&&keep&&!quick&&CFAbsoluteTimeGetCurrent()-t>0.25) dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0),^{ @autoreleasepool{ [UIImageJPEGRepresentation(u,0.88) writeToFile:keep atomically:YES]; } });
        return u;
    }
}
@end
