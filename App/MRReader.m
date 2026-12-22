#import "MRReader.h"
#import "MRStore.h"
#import "MRProvider.h"
#import "MRImage.h"
#include <float.h>

// ------------------------------------------------------------------ one page
@interface MRPageView : UIView
@property(nonatomic) NSInteger page;
@property(nonatomic,readonly) BOOL hasImage, failed;
@property(nonatomic) BOOL hires;
- (void)showImage:(UIImage *)i;
- (void)showError:(NSString *)e;
- (void)showLoading;
- (void)showBlank;
@end
@implementation MRPageView{ NSMutableArray *_tiles; CGFloat _imgH; UIActivityIndicatorView *_spin; UILabel *_label; }
- (instancetype)initWithFrame:(CGRect)f{ if((self=[super initWithFrame:f])){ self.clipsToBounds=YES; _tiles=[NSMutableArray array]; } return self; }
- (void)clear{ for(NSDictionary *t in _tiles) [t[@"l"] removeFromSuperlayer]; [_tiles removeAllObjects]; [_label removeFromSuperview]; _label=nil; [_spin stopAnimating]; [_spin removeFromSuperview]; _spin=nil; _hasImage=_failed=NO; _hires=NO; }
- (void)showImage:(UIImage *)i{
    [self clear]; CGImageRef im=i.CGImage; if(!im) return; _hasImage=YES;
    // Long webtoon strips exceed the iPad 2's largest texture, so tall images are shown as stacked tiles.
    size_t w=CGImageGetWidth(im),h=CGImageGetHeight(im),step=h>2048?1024:h; _imgH=h;
    for(size_t y=0;y<h;y+=step){
        size_t th=MIN(step,h-y); CGImageRef part=(step==h)?CGImageRetain(im):CGImageCreateWithImageInRect(im,CGRectMake(0,y,w,th)); if(!part) continue;
        CALayer *l=[CALayer layer]; l.contents=(__bridge id)part; l.opaque=YES; CGImageRelease(part);
        [self.layer addSublayer:l]; [_tiles addObject:@{@"l":l,@"y":@(y),@"h":@(th)}];
    }
    [self setNeedsLayout];
}
- (void)showError:(NSString *)e{
    [self clear]; _failed=YES; _label=[UILabel new]; _label.numberOfLines=0; _label.textAlignment=NSTextAlignmentCenter; _label.textColor=[UIColor colorWithWhite:0.75 alpha:1]; _label.font=[UIFont systemFontOfSize:16];
    _label.text=[NSString stringWithFormat:@"%@\n\n%@",e?:@"",T(@"Tap to try again",@"Toque para tentar de novo")]; [self addSubview:_label]; [self setNeedsLayout];
}
- (void)showBlank{ [self clear]; self.backgroundColor=[UIColor colorWithWhite:0.96 alpha:1]; }
- (void)showLoading{ [self clear]; _spin=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge]; [self addSubview:_spin]; [_spin startAnimating]; [self setNeedsLayout]; }
- (void)layoutSubviews{
    [super layoutSubviews]; CGRect b=self.bounds; [CATransaction begin]; [CATransaction setDisableActions:YES];
    for(NSDictionary *t in _tiles){
        CGFloat y=[t[@"y"] doubleValue],h=[t[@"h"] doubleValue],k=b.size.height/MAX(_imgH,1);
        CGFloat a=round(y*k),z=round((y+h)*k); [(CALayer *)t[@"l"] setFrame:CGRectMake(0,a,b.size.width,z-a)];
    }
    [CATransaction commit];
    CGPoint c=CGPointMake(CGRectGetMidX(b),MIN(CGRectGetMidY(b),500)); _spin.center=c;
    CGSize ls=[_label sizeThatFits:CGSizeMake(MAX(b.size.width-40,60),CGFLOAT_MAX)]; _label.frame=CGRectMake((b.size.width-ls.width)/2,c.y-ls.height/2,ls.width,ls.height);
}
@end

// ------------------------------------------------------------------ one screen in the paged modes (one or two pages, zoomable)
@interface MRSpreadView : UIScrollView<UIScrollViewDelegate>
@property(nonatomic,strong) NSArray *pages;       // MRPageView in reading order
@property(nonatomic) BOOL rtl;
@property(nonatomic,copy) CGFloat (^aspect)(NSInteger page);
@property(nonatomic,copy) void (^wantsHires)(MRPageView *v);
- (void)relayout;
- (void)toggleZoomAt:(CGPoint)p;
@end
@implementation MRSpreadView{ UIView *_box; }
- (instancetype)initWithFrame:(CGRect)f{
    if((self=[super initWithFrame:f])){ _box=[[UIView alloc] initWithFrame:self.bounds]; [self addSubview:_box]; self.delegate=self; self.minimumZoomScale=1; self.maximumZoomScale=4; self.showsHorizontalScrollIndicator=self.showsVerticalScrollIndicator=NO; self.scrollsToTop=NO; self.bouncesZoom=YES; }
    return self;
}
- (void)setPages:(NSArray *)p{ for(UIView *v in _pages) [v removeFromSuperview]; _pages=p; for(UIView *v in p) [_box addSubview:v]; [self relayout]; }
- (void)relayout{
    [self setZoomScale:1 animated:NO]; CGSize s=self.bounds.size; _box.frame=CGRectMake(0,0,s.width,s.height); self.contentSize=s;
    CGFloat sum=0; for(MRPageView *v in _pages) sum+=_aspect?_aspect(v.page):0.7; if(sum<=0) return;
    CGFloat h=MIN(s.height,s.width/sum), x=round((s.width-h*sum)/2), y=round((s.height-h)/2);
    for(MRPageView *v in (_rtl?_pages.reverseObjectEnumerator.allObjects:_pages)){ CGFloat w=h*(_aspect?_aspect(v.page):0.7); v.frame=CGRectIntegral(CGRectMake(x,y,w,h)); x+=w; }
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)s{ return _box; }
- (void)scrollViewDidEndZooming:(UIScrollView *)s withView:(UIView *)v atScale:(CGFloat)k{ if(k>1.2) for(MRPageView *p in _pages) if(p.hasImage&&!p.hires&&_wantsHires) _wantsHires(p); }
- (void)toggleZoomAt:(CGPoint)p{
    if(self.zoomScale>1.05){ [self setZoomScale:1 animated:YES]; return; }
    CGPoint c=[self convertPoint:p toView:_box]; CGSize s=self.bounds.size; CGFloat k=2; [self zoomToRect:CGRectMake(c.x-s.width/k/2,c.y-s.height/k/2,s.width/k,s.height/k) animated:YES];
}
@end

// ------------------------------------------------------------------ end of chapter
@interface MREndView : UIView
@property(nonatomic,strong) UIButton *next;
- (instancetype)initWithTitle:(NSString *)t next:(NSString *)n;
@end
@implementation MREndView{ UILabel *_l; }
- (instancetype)initWithTitle:(NSString *)t next:(NSString *)n{
    if((self=[super initWithFrame:CGRectZero])){
        _l=[UILabel new]; _l.numberOfLines=0; _l.textAlignment=NSTextAlignmentCenter; _l.textColor=[UIColor colorWithWhite:0.8 alpha:1]; _l.font=[UIFont systemFontOfSize:18];
        _l.text=[NSString stringWithFormat:@"%@\n%@%@",T(@"End of",@"Fim de"),t?:@"",n?@"":T(@"\n\nThis is the last chapter available.",@"\n\nEste é o último capítulo disponível.")]; [self addSubview:_l];
        if(n){ _next=[UIButton buttonWithType:UIButtonTypeSystem]; [_next setTitle:[NSString stringWithFormat:T(@"Next: %@",@"Próximo: %@"),n] forState:UIControlStateNormal]; _next.titleLabel.font=[UIFont boldSystemFontOfSize:19]; _next.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail; [_next setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; _next.backgroundColor=[UIColor colorWithRed:0.82 green:0.27 blue:0.30 alpha:1]; _next.layer.cornerRadius=8; [self addSubview:_next]; }
    }
    return self;
}
- (void)layoutSubviews{
    [super layoutSubviews]; CGSize b=self.bounds.size; CGFloat w=MIN(b.width-40,520); CGSize s=[_l sizeThatFits:CGSizeMake(w,CGFLOAT_MAX)]; CGFloat tot=s.height+(_next?24+50:0),y=(b.height-tot)/2;
    _l.frame=CGRectIntegral(CGRectMake((b.width-w)/2,y,w,s.height)); _next.frame=CGRectIntegral(CGRectMake((b.width-MIN(w,420))/2,y+s.height+24,MIN(w,420),50));
}
@end

// ------------------------------------------------------------------ the reader
@interface MRReaderVC()<UIScrollViewDelegate,UIGestureRecognizerDelegate>
@end
@implementation MRReaderVC{
    NSArray *_chs; NSInteger _ci; NSString *_series,*_seriesTitle; BOOL _longStrip;
    NSString *_mode; BOOL _coverAlone;
    MRProvider *_prov; NSInteger _gen; NSInteger _count, _page; BOOL _atEnd;
    NSMutableDictionary *_aspects, *_waiting, *_views; NSMutableSet *_wide, *_decoding; NSArray *_spreads; NSInteger _idx, _anim;
    UIScrollView *_sv; MREndView *_end; BOOL _laying; CGSize _laidFor; NSMutableArray *_tops;
    UIView *_top,*_bottom; UILabel *_title,*_pos,*_msg; UIButton *_close,*_modeB,*_blankB,*_prevB,*_nextB,*_retry; UISlider *_slider; UIActivityIndicatorView *_spin; BOOL _bars;
    UITapGestureRecognizer *_side,*_center,*_double; dispatch_queue_t _dq; BOOL _pendingWide; NSInteger _shown,_lay,_start; NSMutableSet *_blanks; NSCache *_ic;
}
static NSInteger gStart;      // handed to the reader being created
+ (void)openImagesIn:(NSString *)folder at:(NSInteger)image from:(UIViewController *)vc{
    MRChapter *c=[MRChapter new]; c.kind=@"dir"; c.ident=folder; c.title=folder.lastPathComponent; gStart=image+1; [self open:@[c] at:0 series:c.key title:nil longStrip:NO from:vc]; gStart=0;
}
+ (void)open:(NSArray *)c at:(NSInteger)i series:(NSString *)k title:(NSString *)t longStrip:(BOOL)ls from:(UIViewController *)vc{
    if(i<0||i>=(NSInteger)c.count||vc.presentedViewController) return;
    MRReaderVC *r=[MRReaderVC new]; r->_chs=[c copy]; r->_ci=i; r->_series=[k copy]; r->_seriesTitle=[t copy]; r->_longStrip=ls; r->_start=gStart;
    r.modalPresentationStyle=UIModalPresentationFullScreen; r.modalTransitionStyle=UIModalTransitionStyleCrossDissolve; [vc presentViewController:r animated:YES completion:nil];
}
- (BOOL)prefersStatusBarHidden{ return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations{ return UIInterfaceOrientationMaskAll; }
- (UIButton *)btn:(NSString *)t sel:(SEL)s in:(UIView *)v{ UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; [b setTitle:t forState:UIControlStateNormal]; [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.3] forState:UIControlStateDisabled]; b.titleLabel.font=[UIFont systemFontOfSize:17]; [b addTarget:self action:s forControlEvents:UIControlEventTouchUpInside]; [v addSubview:b]; return b; }
- (void)viewDidLoad{
    [super viewDidLoad]; self.view.backgroundColor=[UIColor blackColor]; self.automaticallyAdjustsScrollViewInsets=NO;
    _dq=dispatch_queue_create("mangapad.decode",DISPATCH_QUEUE_SERIAL); _coverAlone=YES; _anim=-1; _ic=[NSCache new]; _ic.totalCostLimit=56*1024*1024;
    _mode=[[MRStore shared] modeForSeries:_series]?:(_longStrip?@"vertical":[MRStore shared].readMode);
    _sv=[[UIScrollView alloc] initWithFrame:self.view.bounds]; _sv.delegate=self; _sv.showsHorizontalScrollIndicator=NO; _sv.scrollsToTop=NO; _sv.indicatorStyle=UIScrollViewIndicatorStyleWhite; [self.view addSubview:_sv];
    _spin=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge]; [self.view addSubview:_spin];
    _msg=[UILabel new]; _msg.numberOfLines=0; _msg.textAlignment=NSTextAlignmentCenter; _msg.textColor=[UIColor colorWithWhite:0.8 alpha:1]; _msg.font=[UIFont systemFontOfSize:18]; _msg.hidden=YES; [self.view addSubview:_msg];
    _retry=[self btn:T(@"Try again",@"Tentar de novo") sel:@selector(reload) in:self.view]; _retry.hidden=YES;
    UIColor *bar=[UIColor colorWithWhite:0.08 alpha:0.92];
    _top=[UIView new]; _top.backgroundColor=bar; [self.view addSubview:_top]; _bottom=[UIView new]; _bottom.backgroundColor=bar; [self.view addSubview:_bottom];
    _close=[self btn:T(@"Close",@"Fechar") sel:@selector(closeTap) in:_top]; _modeB=[self btn:T(@"Reading mode",@"Modo de leitura") sel:@selector(modeTap) in:_top]; _blankB=[self btn:T(@"Blank page",@"Página em branco") sel:@selector(blankTap) in:_top];
    _title=[UILabel new]; _title.textColor=[UIColor whiteColor]; _title.font=[UIFont boldSystemFontOfSize:16]; _title.textAlignment=NSTextAlignmentCenter; _title.lineBreakMode=NSLineBreakByTruncatingMiddle; [_top addSubview:_title];
    _prevB=[self btn:@"" sel:@selector(leftChapter) in:_bottom]; _nextB=[self btn:@"" sel:@selector(rightChapter) in:_bottom];
    _slider=[UISlider new]; _slider.minimumTrackTintColor=[UIColor colorWithRed:0.82 green:0.27 blue:0.30 alpha:1]; [_slider addTarget:self action:@selector(slide) forControlEvents:UIControlEventValueChanged]; [_slider addTarget:self action:@selector(slideEnd) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel]; [_bottom addSubview:_slider];
    _pos=[UILabel new]; _pos.textColor=[UIColor whiteColor]; _pos.textAlignment=NSTextAlignmentCenter; _pos.font=[UIFont systemFontOfSize:14]; [_bottom addSubview:_pos];
    // Side taps turn the page at once; only the middle waits to tell a tap from a double tap.
    _side=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(sideTap:)]; _center=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(centerTap:)];
    _double=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)]; _double.numberOfTapsRequired=2; [_center requireGestureRecognizerToFail:_double];
    for(UITapGestureRecognizer *g in @[_side,_center,_double]){ g.delegate=self; [_sv addGestureRecognizer:g]; }
    [self setBars:YES animated:NO]; [self loadChapter:_ci atEnd:NO];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(goingAway) name:UIApplicationDidEnterBackgroundNotification object:nil];
}
- (void)dealloc{ [[NSNotificationCenter defaultCenter] removeObserver:self]; [_prov cancel]; _sv.delegate=nil; }
- (void)viewWillAppear:(BOOL)a{ [super viewWillAppear:a]; if([MRStore shared].keepAwake) [UIApplication sharedApplication].idleTimerDisabled=YES; }
- (void)viewWillDisappear:(BOOL)a{ [super viewWillDisappear:a]; [UIApplication sharedApplication].idleTimerDisabled=NO; [self goingAway]; }
- (void)goingAway{ [self saveProgress]; [[MRStore shared] saveNow]; }
- (void)closeTap{
    [self saveProgress]; [_prov cancel]; _gen++; UIViewController *p=self.presentingViewController;
    [p dismissViewControllerAnimated:YES completion:^{ [[NSNotificationCenter defaultCenter] postNotificationName:MRStoreChanged object:nil]; }];
}
- (BOOL)vertical{ return [_mode isEqualToString:@"vertical"]; }
- (BOOL)rtl{ return [_mode isEqualToString:@"rtl"]; }

// ---------------- chapters
- (void)reload{ [self loadChapter:_ci atEnd:NO]; }
- (void)loadChapter:(NSInteger)i atEnd:(BOOL)end{
    [self saveProgress]; [_prov cancel]; _gen++; NSInteger g=_gen; _ci=i; MRChapter *c=_chs[i];
    [self clearViews]; _aspects=[NSMutableDictionary dictionary]; _waiting=[NSMutableDictionary dictionary]; _wide=[NSMutableSet set]; _decoding=[NSMutableSet set]; _count=0; _atEnd=NO; _spreads=nil; _pendingWide=NO; [_ic removeAllObjects]; _blanks=[[[MRStore shared] blanksFor:c.key] mutableCopy]; _coverAlone=[[MRStore shared] coverAloneFor:c.key];
    _msg.hidden=_retry.hidden=YES; [_spin startAnimating]; _title.text=_seriesTitle.length&&![_seriesTitle isEqualToString:c.displayTitle]?[NSString stringWithFormat:@"%@ · %@",_seriesTitle,c.displayTitle]:c.displayTitle;
    [self updateBars]; _prov=[MRProvider providerFor:c]; __weak MRReaderVC *w=self;
    [_prov prepare:^(NSError *e){
        MRReaderVC *s=w; if(!s||s->_gen!=g) return; [s->_spin stopAnimating];
        if(e){ s->_msg.text=e.localizedDescription; s->_msg.hidden=s->_retry.hidden=NO; [s setBars:YES animated:YES]; [s.view setNeedsLayout]; return; }
        s->_count=s->_prov.count; NSDictionary *p=[[MRStore shared] progressFor:c.key]; NSInteger pg=[p[@"p"] integerValue];
        if(pg>=s->_count-1) pg=0;      // finished before: start again
        if(s->_start>0){ pg=MIN(s->_start,s->_count)-1; s->_start=0; }      // a picture chosen in the list
        s->_page=end?s->_count-1:MAX(0,pg);
        [[MRStore shared] touchSeries:s->_series chapter:c]; [[MRStore shared] addRecent:c]; [s layoutAll];
    }];
}
- (void)saveProgress{ if(_count>0) [[MRStore shared] setPage:_page of:_count forChapter:[_chs[_ci] key]]; }
- (void)go:(NSInteger)dir{ NSInteger n=MRNextChapterIndex(_chs,_ci,dir); if(n!=NSNotFound) [self loadChapter:n atEnd:NO]; }
- (void)nextChapter{ [self go:1]; }
- (void)leftChapter{ [self go:self.rtl?1:-1]; }
- (void)rightChapter{ [self go:self.rtl?-1:1]; }

// ---------------- layout
- (void)clearViews{ for(UIView *v in _views.allValues) [v removeFromSuperview]; _views=[NSMutableDictionary dictionary]; [_end removeFromSuperview]; _end=nil; }
- (CGFloat)aspectOf:(NSInteger)p{ NSNumber *a=_aspects[@(p)]; return a?a.doubleValue:0.7; }
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews]; CGRect b=self.view.bounds; CGFloat W=b.size.width,H=b.size.height;
    _spin.center=CGPointMake(W/2,H/2); CGSize ms=[_msg sizeThatFits:CGSizeMake(MIN(W-60,520),CGFLOAT_MAX)]; _msg.frame=CGRectIntegral(CGRectMake((W-ms.width)/2,H/2-ms.height-10,ms.width,ms.height)); _retry.frame=CGRectMake(W/2-100,H/2+10,200,44);
    CGFloat ty=_bars?0:-50,by=_bars?H-84:H; _top.frame=CGRectMake(0,ty,W,50); _bottom.frame=CGRectMake(0,by,W,84);
    _close.frame=CGRectMake(8,3,90,44); _modeB.frame=CGRectMake(W-168,3,160,44); CGFloat bw=self.paired?160:0; _blankB.hidden=!self.paired; _blankB.frame=CGRectMake(W-168-bw,3,bw,44); _title.frame=CGRectMake(176+bw,3,MAX(W-352-bw*2,60),44);
    _pos.frame=CGRectMake(0,6,W,18); _prevB.frame=CGRectMake(8,30,130,44); _nextB.frame=CGRectMake(W-138,30,130,44); _slider.transform=CGAffineTransformIdentity; _slider.frame=CGRectMake(148,30,MAX(W-296,60),44); if(self.rtl) _slider.transform=CGAffineTransformMakeScale(-1,1);
    if(!CGSizeEqualToSize(_laidFor,b.size)){ if(_count) [self layoutAll]; else _sv.frame=b; }
}
- (void)layoutAll{
    _laying=YES; _anim=-1; _lay++; [_decoding removeAllObjects]; [self clearViews]; CGRect b=self.view.bounds; _laidFor=b.size; _sv.frame=b; CGFloat W=b.size.width,H=b.size.height;
    NSInteger n=MRNextChapterIndex(_chs,_ci,1); MRChapter *nc=n==NSNotFound?nil:_chs[n];
    _end=[[MREndView alloc] initWithTitle:[_chs[_ci] displayTitle] next:nc.displayTitle]; [_end.next addTarget:self action:@selector(nextChapter) forControlEvents:UIControlEventTouchUpInside]; [_sv addSubview:_end];
    if(self.vertical){
        _sv.pagingEnabled=NO; _sv.showsVerticalScrollIndicator=YES; _sv.alwaysBounceVertical=YES; [self computeTops];
        _sv.contentOffset=CGPointMake(0,_page>0?[_tops[_page] doubleValue]:0);
    }else{
        _sv.pagingEnabled=YES; _sv.showsVerticalScrollIndicator=NO; _sv.alwaysBounceVertical=NO; [self buildSpreads];
        NSInteger ns=(NSInteger)_spreads.count+1; _sv.contentSize=CGSizeMake(W*ns,H); _idx=[self spreadOf:_page]; _end.frame=CGRectMake([self xOf:ns-1],0,W,H); _sv.contentOffset=CGPointMake([self xOf:_idx],0);
    }
    _laying=NO; _shown=-1; [self refresh]; [self.view setNeedsLayout];
}
- (BOOL)paired{ return !self.vertical&&[MRStore shared].twoUp&&self.view.bounds.size.width>self.view.bounds.size.height; }
- (void)buildSpreads{ _spreads=MRBuildSpreadsWithBlanks(_count,_wide,self.paired,_coverAlone,_blanks); }
static NSInteger firstReal(NSArray *s){ for(NSNumber *n in s) if(n.integerValue>=0) return n.integerValue; return 0; }
static NSInteger lastReal(NSArray *s){ for(NSNumber *n in s.reverseObjectEnumerator) if(n.integerValue>=0) return n.integerValue; return 0; }
- (NSInteger)spreadOf:(NSInteger)p{ for(NSInteger i=0;i<(NSInteger)_spreads.count;i++) if([_spreads[i] containsObject:@(p)]) return i; return 0; }
- (CGFloat)xOf:(NSInteger)i{ return self.view.bounds.size.width*(self.rtl?(NSInteger)_spreads.count-i:i); }
- (CGFloat)stripW{ return MIN(self.view.bounds.size.width,768); }
- (void)computeTops{
    CGFloat W=self.view.bounds.size.width,w=self.stripW,y=0; _tops=[NSMutableArray arrayWithCapacity:(NSUInteger)_count+1];
    for(NSInteger i=0;i<_count;i++){ [_tops addObject:@(y)]; y+=MAX(1,round(w/MAX([self aspectOf:i],0.01))); } [_tops addObject:@(y)];
    _sv.contentSize=CGSizeMake(W,y+320); _end.frame=CGRectMake(0,y,W,320);
}
- (CGRect)stripFrame:(NSInteger)i{ CGFloat y=[_tops[i] doubleValue],w=self.stripW; return CGRectMake(round((self.view.bounds.size.width-w)/2),y,w,[_tops[i+1] doubleValue]-y); }
- (NSInteger)pageAtY:(CGFloat)y{ NSInteger lo=0,hi=_count-1; while(lo<hi){ NSInteger m=(lo+hi+1)/2; if([_tops[m] doubleValue]<=y) lo=m; else hi=m-1; } return lo; }

// Creates the pages near the screen, drops the rest, and works out the current page.
- (void)refresh{
    if(!_count||_laying) return; CGFloat W=_sv.bounds.size.width,H=_sv.bounds.size.height; if(W<1) return;
    if(self.vertical){
        CGFloat y=_sv.contentOffset.y; NSInteger a=[self pageAtY:y-H*0.6],z=[self pageAtY:y+H*1.6];
        for(NSNumber *k in _views.allKeys) if(k.integerValue<a||k.integerValue>z){ [_views[k] removeFromSuperview]; [_views removeObjectForKey:k]; }
        for(NSInteger i=a;i<=z;i++) if(!_views[@(i)]){ MRPageView *v=[[MRPageView alloc] initWithFrame:[self stripFrame:i]]; v.page=i; [_sv insertSubview:v atIndex:0]; _views[@(i)]=v; [v showLoading]; }
        BOOL bottom=y+H>=[_tops[_count] doubleValue]-2; _page=bottom?_count-1:[self pageAtY:y+H*0.4]; _atEnd=bottom;
        // The page on screen loads first, then the ones after it, then the ones before.
        NSInteger c=[self pageAtY:MAX(0,y)]; for(NSInteger i=c;i<=z;i++) [self loadInto:_views[@(i)]]; for(NSInteger i=c-1;i>=a;i--) [self loadInto:_views[@(i)]];
        if(_shown!=_page){ [self prefetchFrom:z+1]; for(NSInteger i=z+1;i<=MIN(z+3,_count-1);i++) [self warm:i]; }
    }else{
        NSInteger ns=(NSInteger)_spreads.count+1,raw=(NSInteger)round(_sv.contentOffset.x/W); raw=MAX(0,MIN(ns-1,raw)); _idx=self.rtl?ns-1-raw:raw;
        for(NSNumber *k in _views.allKeys) if(labs((long)(k.integerValue-_idx))>1){ [_views[k] removeFromSuperview]; [_views removeObjectForKey:k]; }
        for(NSNumber *o in @[@0,@1,@(-1)]){ NSInteger i=_idx+o.integerValue; if(i<0||i>=ns-1) continue; MRSpreadView *s=_views[@(i)]; if(!s){ s=[self makeSpread:i]; _views[@(i)]=s; [_sv addSubview:s]; } for(MRPageView *v in s.pages) [self loadInto:v]; }
        _atEnd=_idx==ns-1; if(!_atEnd) _page=lastReal(_spreads[_idx]); else _page=_count-1;
        if(_shown!=_page){ [self prefetchFrom:_page+2]; for(NSNumber *o in @[@2,@3,@(-2)]){ NSInteger i=_idx+o.integerValue; if(i>=0&&i<ns-1) for(NSNumber *p in _spreads[i]) [self warm:p.integerValue]; } }
    }
    if(_shown!=_page){ _shown=_page; [self updateBars]; }
}
- (MRSpreadView *)makeSpread:(NSInteger)i{
    MRSpreadView *s=[[MRSpreadView alloc] initWithFrame:CGRectMake([self xOf:i],0,_sv.bounds.size.width,_sv.bounds.size.height)]; s.rtl=self.rtl; __weak MRReaderVC *w=self;
    NSInteger real=firstReal(_spreads[i]); s.aspect=^CGFloat(NSInteger p){ MRReaderVC *me=w; return me?[me aspectOf:p<0?real:p]:0.7; };     // an empty page is as big as its neighbour
    s.wantsHires=^(MRPageView *v){ [w loadHires:v]; };
    NSMutableArray *a=[NSMutableArray array]; for(NSNumber *p in _spreads[i]){ MRPageView *v=[MRPageView new]; v.page=p.integerValue; if(v.page<0) [v showBlank]; else [v showLoading]; [a addObject:v]; } s.pages=a; return s;
}

// ---------------- images
- (void)data:(NSInteger)p then:(void(^)(NSData *,NSError *))b{       // one fetch per page, however many ask for it
    NSMutableArray *w=_waiting[@(p)]; if(w){ if(b) [w addObject:[b copy]]; return; }
    w=[NSMutableArray array]; if(b) [w addObject:[b copy]]; _waiting[@(p)]=w; NSInteger g=_gen; __weak MRReaderVC *me=self;
    [_prov page:p done:^(NSData *d,NSError *e){ MRReaderVC *s=me; if(!s||s->_gen!=g) return; NSArray *l=s->_waiting[@(p)]; [s->_waiting removeObjectForKey:@(p)]; for(void(^x)(NSData *,NSError *) in l) x(d,e); }];
}
- (void)prefetchFrom:(NSInteger)p{ if([_prov isKindOfClass:NSClassFromString(@"MRNetProvider")]) for(NSInteger i=p;i<MIN(p+3,_count);i++){ NSString *k=[NSString stringWithFormat:@"pre%ld",(long)i]; if([_decoding containsObject:k]) continue; [_decoding addObject:k]; [self data:i then:nil]; } }
- (MRPageView *)viewOf:(NSInteger)p{ if(self.vertical) return _views[@(p)]; for(MRSpreadView *s in _views.allValues) for(MRPageView *v in s.pages) if(v.page==p) return v; return nil; }
- (NSString *)cacheKey:(NSInteger)p{ CGSize b=self.view.bounds.size; return self.vertical?[NSString stringWithFormat:@"v-%ld-%.0f",(long)p,self.stripW]:[NSString stringWithFormat:@"p-%ld-%.0f-%.0f",(long)p,b.width,b.height]; }
// A plain function on purpose: background work must not hold on to the screen, or iOS could release it on the wrong thread.
static UIImage *drawOne(MRProvider *pr,NSInteger p,NSData *d,CGFloat mw,CGFloat mh){ return pr.drawsPages?[pr drawPage:p w:mw h:mh pixels:9.0e6]:MRDecode(d,mw,mh,9.0e6); }
- (void)keep:(UIImage *)i as:(NSString *)k{ if(i) [_ic setObject:i forKey:k cost:(NSUInteger)(i.size.width*i.size.height*4)]; }
// Draws a page before it's needed, so it's ready when you get there.
- (void)warm:(NSInteger)p{
    NSString *k=[NSString stringWithFormat:@"warm%ld",(long)p],*ck=[self cacheKey:p]; if(p<0||p>=_count||[_decoding containsObject:k]||[_decoding containsObject:@(p)]||[_ic objectForKey:ck]) return;
    [_decoding addObject:k]; NSInteger g=_gen,lay=_lay; CGSize b=self.view.bounds.size; CGFloat sc=[UIScreen mainScreen].scale; BOOL vert=self.vertical; CGFloat mw=(vert?self.stripW:b.width)*sc,mh=vert?0:b.height*sc; __weak MRReaderVC *w=self;
    [self data:p then:^(NSData *d,NSError *e){
        MRReaderVC *s=w; if(!s||s->_gen!=g||s->_lay!=lay) return; if(!d){ [s->_decoding removeObject:k]; return; } MRProvider *pr=s->_prov;
        dispatch_async(s->_dq,^{ @autoreleasepool{
            __block BOOL go=NO; dispatch_sync(dispatch_get_main_queue(),^{ MRReaderVC *x=w; if(!x||x->_gen!=g||x->_lay!=lay) return; if(labs((long)(p-x->_page))>9||[x->_ic objectForKey:ck]) [x->_decoding removeObject:k]; else go=YES; }); if(!go) return;
            UIImage *i=drawOne(pr,p,d,mw,mh);
            dispatch_async(dispatch_get_main_queue(),^{ MRReaderVC *x=w; if(!x||x->_gen!=g||x->_lay!=lay) return; [x->_decoding removeObject:k]; if(!i) return; [x keep:i as:ck]; [x gotAspect:i.size.width/MAX(i.size.height,1) page:p]; });
        } });
    }];
}
- (void)loadInto:(MRPageView *)v{
    if(!v||v.page<0||v.hasImage||v.failed) return; NSInteger p=v.page,g=_gen,lay=_lay; NSNumber *k=@(p); if([_decoding containsObject:k]) return;
    CGSize b=self.view.bounds.size; NSString *ck=[self cacheKey:p]; UIImage *hit=[_ic objectForKey:ck];
    if(hit){ [v showImage:hit]; return; }
    [_decoding addObject:k];
    __weak MRReaderVC *w=self;
    [self data:p then:^(NSData *d,NSError *e){
        MRReaderVC *s=w; if(!s||s->_lay!=lay) return; if(!d){ [s->_decoding removeObject:k]; [[s viewOf:p] showError:e.localizedDescription]; return; }
        if(![s viewOf:p]){ [s->_decoding removeObject:k]; return; }
        CGFloat sc=[UIScreen mainScreen].scale; BOOL vert=s.vertical; CGFloat mw=(vert?s.stripW:b.width)*sc,mh=vert?0:b.height*sc;
        MRProvider *pr=s->_prov;
        dispatch_async(s->_dq,^{ @autoreleasepool{
            __block BOOL need=NO; dispatch_sync(dispatch_get_main_queue(),^{ MRReaderVC *t=w; if(!t||t->_gen!=g||t->_lay!=lay) return; MRPageView *pv=[t viewOf:p]; UIImage *hit=[t->_ic objectForKey:ck]; need=pv&&!hit; if(!need) [t->_decoding removeObject:k]; if(pv&&hit) [pv showImage:hit]; }); if(!need) return;   // skipped past already, or drawn ahead meanwhile
            UIImage *i=drawOne(pr,p,d,mw,mh);
            dispatch_async(dispatch_get_main_queue(),^{
                MRReaderVC *t=w; if(!t||t->_gen!=g||t->_lay!=lay) return; [t->_decoding removeObject:k]; [t keep:i as:ck]; MRPageView *pv=[t viewOf:p];
                if(!i){ [pv showError:T(@"This image format can't be shown.",@"Este formato de imagem não pode ser exibido.")]; return; }
                [pv showImage:i]; [t gotAspect:i.size.width/MAX(i.size.height,1) page:p];
            });
        } });
    }];
}
- (void)loadHires:(MRPageView *)v{
    NSInteger p=v.page,g=_gen; __weak MRReaderVC *w=self; __weak MRPageView *wv=v; v.hires=YES;
    [self data:p then:^(NSData *d,NSError *e){ MRReaderVC *s=w; if(!d||!s) return; MRProvider *pr=s->_prov; dispatch_async(s->_dq,^{ @autoreleasepool{ UIImage *i=pr.drawsPages?[pr drawPage:p w:2048 h:2048 pixels:0]:MRDecode(d,2048,2048,0); dispatch_async(dispatch_get_main_queue(),^{ MRReaderVC *t=w; MRPageView *pv=wv; if(i&&t&&t->_gen==g&&pv.window&&pv.page==p){ [pv showImage:i]; pv.hires=YES; } }); } }); }];
}
- (void)gotAspect:(CGFloat)a page:(NSInteger)p{
    CGFloat old=[self aspectOf:p]; BOOL known=_aspects[@(p)]!=nil; _aspects[@(p)]=@(a); if(known&&fabs(old-a)<0.02) return;
    if(self.vertical){
        CGFloat y=_sv.contentOffset.y,mid=y+_sv.bounds.size.height*0.4; NSInteger c=[self pageAtY:mid]; CGFloat before=[_tops[c] doubleValue];
        _laying=YES; [self computeTops]; CGFloat dy=[_tops[c] doubleValue]-before; if(p<c&&fabs(dy)>0.5) _sv.contentOffset=CGPointMake(0,y+dy);   // keep what's on screen still
        for(NSNumber *k in _views) [_views[k] setFrame:[self stripFrame:k.integerValue]]; _laying=NO; [self refresh]; return;
    }
    if(a>1.05&&![_wide containsObject:@(p)]){
        [_wide addObject:@(p)]; NSInteger cur=_atEnd?_count-1:firstReal(_spreads[_idx]); NSArray *was=_spreads; [self buildSpreads];
        if(![was isEqual:_spreads]&&!_sv.dragging&&!_sv.decelerating&&_anim<0){ _page=cur; BOOL end=_atEnd; [self layoutAll]; if(end) _sv.contentOffset=CGPointMake([self xOf:(NSInteger)_spreads.count],0); return; }
        if(![was isEqual:_spreads]){ _spreads=was; [_wide removeObject:@(p)]; [_aspects removeObjectForKey:@(p)]; _aspects[@(p)]=@(a); _pendingWide=YES; }
    }
    for(MRSpreadView *s in _views.allValues) for(MRPageView *v in s.pages) if(v.page==p) [s relayout];
}
- (void)settle{      // re-pair pages once scrolling stops, if a double-page image turned up meanwhile
    _anim=-1; [self refresh]; if(!_pendingWide||self.vertical||!_count) return; _pendingWide=NO;
    for(NSNumber *k in _aspects) if([_aspects[k] doubleValue]>1.05) [_wide addObject:k];
    NSArray *was=_spreads; NSInteger cur=_atEnd?-1:firstReal(_spreads[_idx]); [self buildSpreads]; if([was isEqual:_spreads]) return;
    if(cur<0){ [self layoutAll]; _sv.contentOffset=CGPointMake([self xOf:(NSInteger)_spreads.count],0); } else { _page=cur; [self layoutAll]; }
}
- (void)didReceiveMemoryWarning{
    [super didReceiveMemoryWarning]; [_ic removeAllObjects]; if(self.vertical||!_count) return;
    for(NSNumber *k in _views.allKeys) if(k.integerValue!=_idx){ [_views[k] removeFromSuperview]; [_views removeObjectForKey:k]; }
}

// ---------------- scrolling and taps
- (void)scrollViewDidScroll:(UIScrollView *)s{ if(s==_sv&&!_laying&&_count) [self refresh]; }
- (void)scrollViewWillBeginDragging:(UIScrollView *)s{ _anim=-1; if(_bars) [self setBars:NO animated:YES]; }
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s{ [self settle]; [self saveProgress]; }
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d{ if(!d){ [self settle]; [self saveProgress]; } }
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)s{ [self settle]; [self saveProgress]; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t{
    if([t.view isKindOfClass:[UIControl class]]) return NO; CGFloat x=[t locationInView:self.view].x,W=self.view.bounds.size.width; BOOL side=x<W*0.24||x>W*0.76; return (g==_side)==side;
}
- (MRPageView *)failedAt:(CGPoint)p{ UIView *v=[_sv hitTest:p withEvent:nil]; while(v&&![v isKindOfClass:[MRPageView class]]) v=v.superview; MRPageView *pv=(MRPageView *)v; return pv.failed?pv:nil; }
- (BOOL)retryAt:(CGPoint)p{ MRPageView *f=[self failedAt:p]; if(!f) return NO; [f showLoading]; [self loadInto:f]; return YES; }
- (void)sideTap:(UITapGestureRecognizer *)g{
    if(!_count||[self retryAt:[g locationInView:_sv]]) return; BOOL right=[g locationInView:self.view].x>self.view.bounds.size.width/2; if(_bars) [self setBars:NO animated:YES];
    if(self.vertical){ CGFloat H=_sv.bounds.size.height,y=_sv.contentOffset.y+(right?1:-1)*H*0.85; [_sv setContentOffset:CGPointMake(0,MAX(0,MIN(y,MAX(0,_sv.contentSize.height-H)))) animated:YES]; return; }
    NSInteger from=_anim>=0?_anim:_idx,to=from+((right!=self.rtl)?1:-1);
    if(to>(NSInteger)_spreads.count){ [self nextChapter]; return; } if(to<0) return;
    _anim=to; [_sv setContentOffset:CGPointMake([self xOf:to],0) animated:YES];
}
- (void)centerTap:(UITapGestureRecognizer *)g{ if(_count&&[self retryAt:[g locationInView:_sv]]) return; [self setBars:!_bars animated:YES]; }
- (void)doubleTap:(UITapGestureRecognizer *)g{ if(self.vertical||!_count) return; MRSpreadView *s=_views[@(_idx)]; if([s isKindOfClass:[MRSpreadView class]]) [s toggleZoomAt:[g locationInView:s]]; }

// ---------------- bars
- (void)setBars:(BOOL)on animated:(BOOL)a{ _bars=on; [self.view setNeedsLayout]; void(^b)(void)=^{ [self.view layoutIfNeeded]; self->_top.alpha=self->_bottom.alpha=on?1:0; }; if(a) [UIView animateWithDuration:0.2 animations:b]; else b(); }
- (void)updateBars{
    NSString *next=T(@"Next ch.",@"Próx. cap."),*prev=T(@"Previous ch.",@"Cap. anterior"); BOOL hn=MRNextChapterIndex(_chs,_ci,1)!=NSNotFound,hp=MRNextChapterIndex(_chs,_ci,-1)!=NSNotFound;
    [UIView performWithoutAnimation:^{ [self->_prevB setTitle:self.rtl?next:prev forState:UIControlStateNormal]; [self->_nextB setTitle:self.rtl?prev:next forState:UIControlStateNormal]; [self->_prevB layoutIfNeeded]; [self->_nextB layoutIfNeeded]; }];
    _prevB.enabled=self.rtl?hn:hp; _nextB.enabled=self.rtl?hp:hn; _slider.enabled=_count>1; _slider.maximumValue=MAX(1,_count-1);
    if(!_slider.tracking){ _slider.value=_page; _pos.text=_count?[NSString stringWithFormat:@"%ld / %ld",(long)_page+1,(long)_count]:@""; }
}
- (void)slide{ _pos.text=[NSString stringWithFormat:@"%ld / %ld",(long)lroundf(_slider.value)+1,(long)_count]; }
- (void)slideEnd{
    if(!_count) return; NSInteger p=MAX(0,MIN(_count-1,lroundf(_slider.value)));
    _sv.contentOffset=self.vertical?CGPointMake(0,[_tops[p] doubleValue]):CGPointMake([self xOf:[self spreadOf:p]],0); [self refresh]; [self saveProgress];
}
- (void)savePairs{ [[MRStore shared] setBlanks:_blanks coverAlone:_coverAlone forChapter:[_chs[_ci] key]]; }
- (void)changeBlanks:(void(^)(void))b page:(NSInteger)p{ b(); [self savePairs]; _page=p; [self layoutAll]; [self saveProgress]; }
- (void)blankTap{      // fixes pairs that don't match because the file lost a page
    if(!_count||!self.paired||_atEnd||_idx>=(NSInteger)_spreads.count) return; NSArray *sp=_spreads[_idx]; NSInteger a=firstReal(sp),b=lastReal(sp); NSNumber *blank=nil; for(NSNumber *n in sp) if(n.integerValue<0) blank=n;
    UIAlertController *s=[UIAlertController alertControllerWithTitle:T(@"Pages don't match?",@"As páginas não combinam?") message:T(@"Add an empty page where one is missing.\nIt's remembered for this file.",@"Adicione uma página vazia onde falta uma.\nFica lembrado para este arquivo.") preferredStyle:UIAlertControllerStyleActionSheet];
    void(^add)(NSString *,void(^)(void))=^(NSString *t,void(^x)(void)){ [s addAction:[UIAlertAction actionWithTitle:t style:UIAlertActionStyleDefault handler:^(UIAlertAction *z){ x(); }]]; };
    if(blank){ NSNumber *at=@(-blank.integerValue-1); add(T(@"Remove this blank page",@"Remover esta página em branco"),^{ [self changeBlanks:^{ [self->_blanks removeObject:at]; } page:a]; }); }
    if(![_blanks containsObject:@(a)]) add([NSString stringWithFormat:T(@"Add before page %ld",@"Adicionar antes da página %ld"),(long)a+1],^{ [self changeBlanks:^{ [self->_blanks addObject:@(a)]; } page:a]; });
    if(b!=a) add([NSString stringWithFormat:T(@"Add between pages %ld and %ld",@"Adicionar entre as páginas %ld e %ld"),(long)a+1,(long)b+1],^{ [self changeBlanks:^{ [self->_blanks addObject:@(b)]; } page:a]; });
    if(_blanks.count>1||(_blanks.count&&!blank)) add([NSString stringWithFormat:T(@"Remove all blank pages (%ld)",@"Remover todas as páginas em branco (%ld)"),(long)_blanks.count],^{ [self changeBlanks:^{ [self->_blanks removeAllObjects]; } page:a]; });
    s.popoverPresentationController.sourceView=_blankB; s.popoverPresentationController.sourceRect=_blankB.bounds; [self presentViewController:s animated:YES completion:nil];
}
- (void)modeTap{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:T(@"Reading mode",@"Modo de leitura") message:T(@"Remembered for this series",@"Lembrado para esta série") preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSArray *m in @[@[@"rtl",T(@"Pages, right to left",@"Páginas, da direita para a esquerda")],@[@"ltr",T(@"Pages, left to right",@"Páginas, da esquerda para a direita")],@[@"vertical",T(@"Vertical scroll",@"Rolagem vertical")]])
        [a addAction:[UIAlertAction actionWithTitle:[[_mode isEqualToString:m[0]]?@"✓ ":@"" stringByAppendingString:m[1]] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ self->_mode=m[0]; [[MRStore shared] setMode:m[0] forSeries:self->_series]; if(self->_count) [self layoutAll]; [self updateBars]; }]];
    if(!self.vertical){
        BOOL two=[MRStore shared].twoUp;
        [a addAction:[UIAlertAction actionWithTitle:two?T(@"Landscape: show one page",@"Paisagem: mostrar uma página"):T(@"Landscape: show two pages",@"Paisagem: mostrar duas páginas") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [MRStore shared].twoUp=!two; if(self->_count) [self layoutAll]; [self.view setNeedsLayout]; }]];
        if(two) [a addAction:[UIAlertAction actionWithTitle:T(@"Shift page pairs by one",@"Deslocar os pares em uma página") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ self->_coverAlone=!self->_coverAlone; [self savePairs]; if(self->_count) [self layoutAll]; }]];
    }
    a.popoverPresentationController.sourceView=_modeB; a.popoverPresentationController.sourceRect=_modeB.bounds; [self presentViewController:a animated:YES completion:nil];
}
@end
