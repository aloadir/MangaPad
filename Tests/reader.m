// Random play against the real reader: taps, drags, rotations, mode changes, chapter jumps, slow and failing pages.
#import "MRReader.h"
#import "MRStore.h"
#import "MRProvider.h"
#import "MRImage.h"
CGImageRef mkimg(size_t w,size_t h);
static CGSize shape(int ch,int p){ unsigned h=(ch*7919u+p*104729u)%100; if(ch%3==2) return CGSizeMake(800,h<10?300:h<70?1200:9000); return h<15?CGSizeMake(1400,1000):CGSizeMake(690+h,1000); }
UIImage *MRDecode(NSData *d,CGFloat mw,CGFloat mh,CGFloat mp){ int v[2]; [d getBytes:v length:8]; if(v[1]==4&&v[0]==1) return nil; CGSize s=shape(v[0],v[1]); CGFloat k=1; if(mw>0&&s.width>mw)k=mw/s.width; if(mh>0&&s.height*k>mh)k=mh/s.height; UIImage *i=[UIImage new]; i.size=CGSizeMake(MAX(1,round(s.width*k)),MAX(1,round(s.height*k))); i.CGImage=mkimg(i.size.width,i.size.height); return i; }
@interface Fake:MRProvider{int c;BOOL dead;} @end
@implementation Fake
-(instancetype)initWith:(int)n{if((self=[super init])){c=n;self.drawsPages=n%2;}return self;}
-(void)prepare:(void(^)(NSError*))d{ static const int n[5]={12,7,30,1,2}; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,random()%3*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ if(self->dead&&random()%2) return; self.count=n[self->c%5]; d(self->c==5&&random()%2?MRError(@"no"):nil); }); }
-(void)page:(NSInteger)i done:(void(^)(NSData*,NSError*))d{ if(i<0||i>=self.count)[NSException raise:@"badpage" format:@"%ld of %ld",(long)i,(long)self.count]; int v[2]={c,(int)i}; NSData*x=[NSData dataWithBytes:v length:8]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,random()%6*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ if(self->dead) return; if(random()%12==0) d(nil,MRError(@"fail")); else d(x,nil); }); }
-(void)cancel{dead=YES;} -(id)drawPage:(NSInteger)i w:(double)w h:(double)h pixels:(double)p{ if(i<0||i>=self.count)[NSException raise:@"badpdfpage" format:@"%ld",(long)i]; int v[2]={c,(int)i}; return MRDecode([NSData dataWithBytes:v length:8],w,h,p); } @end
@implementation MRProvider -(void)prepare:(void(^)(NSError*))d{} -(void)page:(NSInteger)i done:(void(^)(NSData*,NSError*))d{} -(void)cancel{} +(MRProvider*)providerFor:(MRChapter*)c{return [[Fake alloc] initWith:c.ident.intValue];} -(id)drawPage:(NSInteger)i w:(double)w h:(double)h pixels:(double)p{return nil;} +(MRProvider*)onlineProviderFor:(MRChapter*)c saver:(BOOL)s{return nil;} @end
#define V(k) [[r valueForKey:k] integerValue]
@interface MRReaderVC(T) -(void)sideTap:(id)g;-(void)centerTap:(id)g;-(void)doubleTap:(id)g;-(void)modeTap;-(void)blankTap;-(void)nextChapter;-(void)leftChapter;-(void)slideEnd;-(void)settle;-(void)closeTap;-(NSInteger)pageAtY:(CGFloat)y; @end
static MRReaderVC *r; static UIViewController *host; static long N,turns,wides,rot,blanks,most; static int bad;
static void fail(NSString*s){ if(bad++<8) printf("FAIL step %ld: %s\n",N,s.UTF8String); }
static UIScrollView *sv(void){return [r valueForKey:@"_sv"];}
static BOOL vert(void){return [[r valueForKey:@"_mode"] isEqual:@"vertical"];}
static void finishAnim(void){ UIScrollView*s=sv(); if(!s.animating) return; CGPoint a=s.contentOffset,b=s.animTo; for(int k=1;k<=4;k++){ s.contentOffset=CGPointMake(a.x+(b.x-a.x)*k/4,a.y+(b.y-a.y)*k/4); } [(id)r scrollViewDidEndScrollingAnimation:s]; }
static void relayout(void){ [r viewDidLayoutSubviews]; for(UIView*v in [[r valueForKey:@"_views"] allValues])[v layoutIfNeeded]; }
static void check(void){
    NSInteger c=V(@"_count"),p=V(@"_page"); if(!c) return; if(p<0||p>=c) fail([NSString stringWithFormat:@"page %ld of %ld",(long)p,(long)c]);
    UIScrollView*s=sv(); if(s.animating||s.dragging) return; CGSize z=r.view.bounds.size;
    if(!vert()){ double f=s.contentOffset.x/z.width; if(fabs(f-round(f))>0.001) fail([NSString stringWithFormat:@"between pages %f",f]); NSArray*sp=[r valueForKey:@"_spreads"]; NSInteger i=V(@"_idx"); if(i<0||i>(NSInteger)sp.count) fail(@"spread index"); else if(i<(NSInteger)sp.count&&![[r valueForKey:@"_views"] objectForKey:@(i)]) fail(@"no view on screen"); NSMutableArray*all=[NSMutableArray array]; for(NSArray*a in sp){ int real=0; for(NSNumber*q in a) if(q.integerValue>=0){ real++; [all addObject:q]; } else if(![[r valueForKey:@"_blanks"] containsObject:@(-q.integerValue-1)]) fail(@"unknown blank page"); if(!real||a.count>2) fail(@"bad pair"); } for(NSInteger k=0;k<c;k++) if(k>=(NSInteger)all.count||[all[k] integerValue]!=k){ fail(@"page lost from pairs"); break; } }
    else if(s.contentOffset.y<[[[r valueForKey:@"_tops"] lastObject] doubleValue]&&![[r valueForKey:@"_views"] objectForKey:@([r pageAtY:s.contentOffset.y])]) fail(@"no strip on screen");
}
static void settledCheck(void){ if(!V(@"_count")||sv().animating) return; // with nothing pending, whatever is on screen must have an image or an error
    if([[r valueForKey:@"_decoding"] count]||[[r valueForKey:@"_waiting"] count]) return; NSDictionary*vs=[r valueForKey:@"_views"]; NSArray*pv=nil; if(vert()){ id x=vs[@([r pageAtY:sv().contentOffset.y])]; pv=x?@[x]:@[]; } else { id x=vs[@(V(@"_idx"))]; pv=x?[x valueForKey:@"pages"]:@[]; }
    for(id v in pv) if([[v valueForKey:@"page"] integerValue]>=0&&![[v valueForKey:@"hasImage"] boolValue]&&![[v valueForKey:@"failed"] boolValue]) fail(@"page stuck loading"); }
static void step(void);
static void later(void){ dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(random()%25==0?14:random()%2)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ @autoreleasepool{ step(); } }); }
static void step(void){
    if(++N>40000){ printf("%ld steps, %ld page turns, %ld rotations, %ld chapters, %ld blank-page changes (up to %ld in a file)\n%s\n",N-1,turns,rot,wides,blanks,most,bad?"READER FAILED":"READER PASSED"); exit(bad!=0); }
    static BOOL quiet; if(N%150==0&&!quiet){ finishAnim(); quiet=YES; N--; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,70*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ @autoreleasepool{ step(); } }); return; }
    if(quiet){ quiet=NO; NSDictionary*vs=[r valueForKey:@"_views"]; if(V(@"_count")){ id x=vs[@(vert()?[r pageAtY:sv().contentOffset.y]:V(@"_idx"))]; for(id v in x?(vert()?@[x]:[x valueForKey:@"pages"]):@[]) if([[v valueForKey:@"page"] integerValue]>=0&&![[v valueForKey:@"hasImage"] boolValue]&&![[v valueForKey:@"failed"] boolValue]) fail(@"page stuck loading"); } }
    check(); settledCheck(); UIScrollView*s=sv(); CGSize z=r.view.bounds.size; UITapGestureRecognizer*g=[UITapGestureRecognizer new]; int k=random()%100;
    if(k<35){ g.at=CGPointMake(random()%3?z.width*0.05:z.width*0.95,z.height/2); [r sideTap:g]; turns++; if(random()%4) finishAnim(); }
    else if(k<50){ if(s.contentSize.width<1) {later();return;} finishAnim(); [(id)r scrollViewWillBeginDragging:s]; s.dragging=YES; if(vert()){ CGFloat m=MAX(0,s.contentSize.height-z.height),y=MAX(-60,MIN(m+60,s.contentOffset.y+(random()%3000-1300))); s.contentOffset=CGPointMake(0,y); s.dragging=NO; s.contentOffset=CGPointMake(0,MAX(0,MIN(m,y))); } else { CGFloat x=s.contentOffset.x,to=MAX(0,MIN(s.contentSize.width-z.width,x+(random()%2?1:-1)*z.width)); s.contentOffset=CGPointMake((x+to)/2,0); s.dragging=NO; s.contentOffset=CGPointMake(to,0);} [(id)r scrollViewDidEndDecelerating:s]; }
    else if(k<55){ finishAnim(); NSInteger before=V(@"_page"),c=V(@"_count"); BOOL end=[[r valueForKey:@"_atEnd"] boolValue]; r.view.frame=CGRectMake(0,0,z.height,z.width); relayout(); rot++; NSInteger a=V(@"_page"); if(c&&!vert()&&!end&&labs((long)(a-before))>1) fail([NSString stringWithFormat:@"rotation moved page %ld to %ld",(long)before,(long)a]); }
    else if(k<62){ finishAnim(); [r modeTap]; UIAlertController*a=(id)r.presentedViewController; r.presentedViewController=nil; UIAlertAction*x=a.actions[random()%a.actions.count]; x.h(x); relayout(); }
    else if(k<66){ finishAnim(); [r nextChapter]; wides++; } else if(k<68){ finishAnim(); [r leftChapter]; }
    else if(k<74){ finishAnim(); UISlider*l=[r valueForKey:@"_slider"]; l.value=random()%40; [r slideEnd]; }
    else if(k<80){ g.at=CGPointMake(z.width/2,z.height/2); [r centerTap:g]; } else if(k<85){ g.at=CGPointMake(z.width/2,z.height/2); [r doubleTap:g]; }
    else if(k<87){ [r didReceiveMemoryWarning]; }
    else if(k<89&&!s.animating){ [r closeTap]; r=nil; [MRReaderVC open:[host valueForKey:@"chs"] at:random()%6 series:@"s" title:@"S" longStrip:NO from:host]; r=(id)host.presentedViewController; if(random()%2) r.view.frame=CGRectMake(0,0,1024,768); [r viewDidLoad]; [r viewWillAppear:YES]; relayout(); }
    else if(k<95){ finishAnim(); NSInteger was=V(@"_page"); BOOL end=[[r valueForKey:@"_atEnd"] boolValue]; [r blankTap]; UIAlertController*a=(id)r.presentedViewController; r.presentedViewController=nil; if(a){ blanks++; UIAlertAction*x=a.actions[random()%a.actions.count]; x.h(x); relayout(); if(!end&&labs((long)(V(@"_page")-was))>1) fail(@"blank page moved you away"); if([[r valueForKey:@"_blanks"] count]>most) most=[[r valueForKey:@"_blanks"] count]; } }
    else relayout();
    later();
}
static void startTest(void){ [MRReaderVC openImagesIn:@"2" at:17 from:host]; r=(id)host.presentedViewController; [r viewDidLoad]; relayout(); }
@interface Host:UIViewController @property(nonatomic,strong)NSArray*chs; @end @implementation Host @end
int main(int c,char**v){ @autoreleasepool{ srandom(c>1?atoi(v[1]):1); NSMutableArray*a=[NSMutableArray array]; for(int i=0;i<6;i++){ MRChapter*x=[MRChapter new]; x.kind=@"md"; x.ident=@(i).stringValue; x.number=@(i).stringValue; [a addObject:x]; } Host*h=[Host new]; h.chs=a; host=h; [MRReaderVC open:a at:0 series:@"s" title:@"S" longStrip:NO from:h]; r=(id)h.presentedViewController; [r viewDidLoad]; relayout(); MRReaderVC*first=r; h.presentedViewController=nil; startTest(); dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ printf(V(@"_page")==17?"ok   opens at the chosen picture\n":"FAIL chosen picture: %ld\n",(long)V(@"_page")); if(V(@"_page")!=17) bad++; host.presentedViewController=first; r=first; later(); }); } dispatch_main(); }
