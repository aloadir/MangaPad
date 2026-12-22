#import "MRImage.h"
#import "MRHTTP.h"
#import "MRProvider.h"
#import "MRPDF.h"
#include "MRZip.h"
#import <ImageIO/ImageIO.h>
#include <webp/decode.h>
#include <sys/stat.h>
static CGFloat fitScale(CGFloat w,CGFloat h,CGFloat mw,CGFloat mh,CGFloat mp){
    CGFloat s=1; if(mw>0&&w*s>mw) s=mw/w; if(mh>0&&h*s>mh) s=mh/h;
    if(mp>0&&w*h*s*s>mp) s=sqrt(mp/(w*h)); return s;
}
static void freeData(void *i,const void *d,size_t n){ free((void *)d); }
static UIImage *decodeWebP(NSData *d,CGFloat mw,CGFloat mh,CGFloat mp){
    WebPDecoderConfig c; if(!WebPInitDecoderConfig(&c)||WebPGetFeatures(d.bytes,d.length,&c.input)!=VP8_STATUS_OK) return nil;
    int w=c.input.width,h=c.input.height; if(w<=0||h<=0||c.input.has_animation) return nil;
    CGFloat s=fitScale(w,h,mw,mh,mp); int ow=MAX(1,(int)round(w*s)), oh=MAX(1,(int)round(h*s));
    if(ow!=w||oh!=h){ c.options.use_scaling=1; c.options.scaled_width=ow; c.options.scaled_height=oh; }
    size_t stride=(size_t)ow*4,len=stride*(size_t)oh; uint8_t *px=malloc(len); if(!px) return nil;
    c.output.colorspace=MODE_bgrA; c.output.is_external_memory=1; c.output.u.RGBA.rgba=px; c.output.u.RGBA.stride=(int)stride; c.output.u.RGBA.size=len;
    VP8StatusCode st=WebPDecode(d.bytes,d.length,&c); WebPFreeDecBuffer(&c.output);
    if(st!=VP8_STATUS_OK){ free(px); return nil; }
    CGDataProviderRef p=CGDataProviderCreateWithData(NULL,px,len,freeData); CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
    CGImageRef im=CGImageCreate((size_t)ow,(size_t)oh,8,32,stride,cs,kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst,p,NULL,NO,kCGRenderingIntentDefault);
    UIImage *u=im?[UIImage imageWithCGImage:im]:nil; CGImageRelease(im); CGColorSpaceRelease(cs); CGDataProviderRelease(p); return u;
}
static UIImage *decode(NSData *d,CGFloat mw,CGFloat mh,CGFloat mp,BOOL turn){
    if(!MRIsImageData(d)) return nil;
    const uint8_t *b=d.bytes; if(!memcmp(b,"RIFF",4)) return decodeWebP(d,mw,mh,mp);
    @autoreleasepool{
        CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)d,(__bridge CFDictionaryRef)@{(id)kCGImageSourceShouldCache:@NO}); if(!src) return nil;
        NSDictionary *pr=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src,0,NULL));
        CGFloat w=[pr[(id)kCGImagePropertyPixelWidth] doubleValue],h=[pr[(id)kCGImagePropertyPixelHeight] doubleValue];
        if(w<=0||h<=0){ CFRelease(src); return nil; }
        if(turn&&[pr[(id)kCGImagePropertyOrientation] integerValue]>=5){ CGFloat t=w; w=h; h=t; }
        CGFloat s=fitScale(w,h,mw,mh,mp); NSInteger side=(NSInteger)ceil(MAX(w,h)*s);
        NSDictionary *o=@{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(id)kCGImageSourceCreateThumbnailWithTransform:@(turn),(id)kCGImageSourceShouldCacheImmediately:@YES,(id)kCGImageSourceThumbnailMaxPixelSize:@(MAX(side,1))};
        CGImageRef im=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)o); CFRelease(src);
        UIImage *u=im?[UIImage imageWithCGImage:im]:nil; CGImageRelease(im); return u;
    }
}
UIImage *MRDecode(NSData *d,CGFloat mw,CGFloat mh,CGFloat mp){ return decode(d,mw,mh,mp,YES); }
UIImage *MRDecodeUnrotated(NSData *d,CGFloat mw,CGFloat mh,CGFloat mp){ return decode(d,mw,mh,mp,NO); }
static dispatch_queue_t coverQ(void){ static dispatch_queue_t q; static dispatch_once_t o; dispatch_once(&o,^{ q=dispatch_queue_create("mangapad.covers",DISPATCH_QUEUE_SERIAL); }); return q; }
static NSCache *mem(void){ static NSCache *c; static dispatch_once_t o; dispatch_once(&o,^{ c=[NSCache new]; c.countLimit=80; }); return c; }
static NSString *coversDir(void){ NSString *p=[MRBaseDir() stringByAppendingPathComponent:@"Covers"]; MREnsureDir(p); return p; }
static UIImage *localCover(NSString *path,int depth){
    BOOL dir=NO; NSFileManager *fm=[NSFileManager defaultManager]; if(![fm fileExistsAtPath:path isDirectory:&dir]) return nil;
    if(!dir){
        if(MRIsPDFName(path)) return MRPDFCover(path);
        if(MRIsImageName(path)) return MRDecode([NSData dataWithContentsOfFile:path],300,450,0);
        if(!MRIsArchiveName(path)) return nil;
        mrzip *z=mrzip_open(path.fileSystemRepresentation); if(!z) return nil; NSString *best=nil; size_t bi=0;
        for(size_t i=0;i<z->count;i++){ NSString *n=@(z->entries[i].name)?:@"~.jpg"; if(MRIsImageName(n)&&(!best||[n localizedStandardCompare:best]==NSOrderedAscending)){ best=n; bi=i; } }
        void *b=NULL; size_t l=0; NSData *d=nil; if(best&&!mrzip_read(z,bi,&b,&l)) d=[NSData dataWithBytesNoCopy:b length:l freeWhenDone:YES];
        mrzip_close(z); return MRDecode(d,300,450,0);
    }
    NSArray *n=[[fm contentsOfDirectoryAtPath:path error:NULL] sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
    for(NSString *f in n) if(MRIsImageName(f)) return MRDecode([NSData dataWithContentsOfFile:[path stringByAppendingPathComponent:f]],300,450,0);
    if(depth<3) for(NSString *f in n){ if([f hasPrefix:@"."]) continue; UIImage *d=localCover([path stringByAppendingPathComponent:f],depth+1); if(d) return d; }
    return nil;
}
@implementation MRCoverView{ NSString *_key; MRRequest *_req; }
- (instancetype)initWithFrame:(CGRect)f{ if((self=[super initWithFrame:f])){ self.contentMode=UIViewContentModeScaleAspectFill; self.clipsToBounds=YES; self.backgroundColor=[UIColor colorWithWhite:0.5 alpha:0.28]; self.layer.cornerRadius=5; } return self; }
- (void)start:(NSString *)key{ [_req cancel]; _req=nil; _key=[key copy]; self.image=key?[mem() objectForKey:key]:nil; }
- (void)put:(UIImage *)i key:(NSString *)k{ if(i) [mem() setObject:i forKey:k]; if([_key isEqualToString:k]) self.image=i; }
- (void)setURL:(NSString *)url keep:(BOOL)keep{
    [self start:url]; if(!url||self.image) return;
    NSString *h=[MRHashKey(url) stringByAppendingString:@"-c"], *kept=[coversDir() stringByAppendingPathComponent:h], *tmp=[MRCacheDir() stringByAppendingPathComponent:h];
    dispatch_async(coverQ(),^{
        NSData *d=[NSData dataWithContentsOfFile:kept]; if(!d){ d=[NSData dataWithContentsOfFile:tmp]; if(d&&keep) [d writeToFile:kept atomically:YES]; }
        UIImage *i=d?MRDecode(d,300,450,0):nil;
        dispatch_async(dispatch_get_main_queue(),^{
            if(i){ [self put:i key:url]; return; }
            if(![self->_key isEqualToString:url]) return;
            self->_req=[[MRHTTP shared] get:url priority:20 done:^(MRResponse *r){
                if(r.error) return;
                dispatch_async(coverQ(),^{ UIImage *n=MRDecode(r.data,300,450,0); if(n) [r.data writeToFile:keep?kept:tmp atomically:YES]; dispatch_async(dispatch_get_main_queue(),^{ [self put:n key:url]; }); });
            }];
        });
    });
}
- (void)setLocalPath:(NSString *)path{
    struct stat st; NSString *key=path&&!stat(path.fileSystemRepresentation,&st)?[path stringByAppendingFormat:@"@%lld-%lld",(long long)st.st_mtime,(long long)st.st_size]:nil;
    [self start:key]; if(!key||self.image) return;
    NSString *kept=[coversDir() stringByAppendingPathComponent:[MRHashKey(key) stringByAppendingString:@"-l"]];
    dispatch_async(coverQ(),^{ @autoreleasepool{
        NSData *d=[NSData dataWithContentsOfFile:kept]; UIImage *i=d?[UIImage imageWithData:d]:nil;
        if(!i){ i=localCover(path,0); if(i) [UIImageJPEGRepresentation(i,0.8) writeToFile:kept atomically:YES]; }
        dispatch_async(dispatch_get_main_queue(),^{ [self put:i key:key]; });
    } });
}
@end
