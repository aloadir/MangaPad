#import <UIKit/UIKit.h>
NSString*const UIApplicationDidEnterBackgroundNotification=@"bg";
CGImageRef mkimg(size_t w,size_t h){CGImageRef i=calloc(1,sizeof*i);i->w=w;i->h=h;i->rc=1;return i;} CGImageRef CGImageRetain(CGImageRef i){__sync_add_and_fetch(&i->rc,1);return i;} void CGImageRelease(CGImageRef i){if(i&&!__sync_sub_and_fetch(&i->rc,1))free(i);} CGImageRef CGImageCreateWithImageInRect(CGImageRef i,CGRect r){return mkimg(r.size.width,r.size.height);}
@implementation UIColor +(UIColor*)blackColor{return [self new];}+(UIColor*)whiteColor{return [self new];}+(UIColor*)colorWithWhite:(CGFloat)w alpha:(CGFloat)a{return [self new];}+(UIColor*)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a{return [self new];} @end
@implementation UIFont +(UIFont*)systemFontOfSize:(CGFloat)s{return [self new];}+(UIFont*)boldSystemFontOfSize:(CGFloat)s{return [self new];} @end
@implementation UIImage @end
@implementation CALayer +(CALayer*)layer{return [self new];}-(void)setContents:(id)c{}-(void)addSublayer:(CALayer*)l{}-(void)removeFromSuperlayer{} @end
@implementation CATransaction +(void)begin{}+(void)commit{}+(void)setDisableActions:(BOOL)a{} @end
@implementation UIView
-(instancetype)initWithFrame:(CGRect)f{if((self=[super init])){_subs=[NSMutableArray array];_layer=[CALayer new];self.frame=f;}return self;}-(instancetype)init{return [self initWithFrame:CGRectZero];}
-(void)setFrame:(CGRect)f{if(isnan(f.origin.x)||isnan(f.origin.y)||isnan(f.size.width)||isnan(f.size.height)||f.size.width<0||f.size.height<0||isinf(f.size.height)){[NSException raise:@"CALayerInvalidGeometry" format:@"%@ %f %f %f %f",self,f.origin.x,f.origin.y,f.size.width,f.size.height];}_frame=f;_bounds.size=f.size;}
-(UIView*)superview{return _sup;}-(UIWindow*)window{UIView*v=self;while(v->_sup)v=v->_sup;return (id)v;}
-(void)addSubview:(UIView*)v{if(!v)[NSException raise:@"nilview" format:@""];[v removeFromSuperview];[_subs addObject:v];v->_sup=self;}-(void)insertSubview:(UIView*)v atIndex:(NSInteger)i{[v removeFromSuperview];[_subs insertObject:v atIndex:i];v->_sup=self;}-(void)removeFromSuperview{UIView*s=_sup;_sup=nil;if(s)[s->_subs removeObjectIdenticalTo:self];}
-(void)setNeedsLayout{}-(void)layoutSubviews{}-(void)layoutIfNeeded{if(_onLayout)_onLayout();[self layoutSubviews];for(UIView*v in [_subs copy])[v layoutIfNeeded];}-(CGSize)sizeThatFits:(CGSize)s{return CGSizeMake(MIN(s.width,200),40);}-(void)addGestureRecognizer:(UIGestureRecognizer*)g{}
-(CGPoint)convertPoint:(CGPoint)p toView:(UIView*)v{return p;}
-(UIView*)hitTest:(CGPoint)p withEvent:(UIEvent*)e{for(UIView*v in _subs.reverseObjectEnumerator){CGRect f=v.frame;if(p.x>=f.origin.x&&p.x<f.origin.x+f.size.width&&p.y>=f.origin.y&&p.y<f.origin.y+f.size.height)return [v hitTest:CGPointMake(p.x-f.origin.x,p.y-f.origin.y) withEvent:e];}return self;}
+(void)animateWithDuration:(double)d animations:(void(^)(void))a{a();}+(void)performWithoutAnimation:(void(^)(void))a{a();} @end
@implementation UIWindow @end @implementation UIImageView @end
@implementation UILabel @end @implementation UIControl -(void)addTarget:(id)t action:(SEL)s forControlEvents:(NSInteger)e{if(![t respondsToSelector:s])[NSException raise:@"nosel" format:@"%@",NSStringFromSelector(s)];} @end
@implementation UIButton -(instancetype)initWithFrame:(CGRect)f{if((self=[super initWithFrame:f]))_titleLabel=[UILabel new];return self;}+(UIButton*)buttonWithType:(NSInteger)t{return [self new];}-(void)setTitle:(NSString*)t forState:(NSInteger)s{_titleLabel.text=t;}-(void)setTitleColor:(UIColor*)t forState:(NSInteger)s{} @end
@implementation UISlider @end @implementation UIActivityIndicatorView -(instancetype)initWithActivityIndicatorStyle:(NSInteger)s{return [super init];}-(void)startAnimating{}-(void)stopAnimating{} @end
@implementation UIScrollView{BOOL _in;}
-(instancetype)initWithFrame:(CGRect)f{if((self=[super initWithFrame:f]))_zoomScale=1;return self;}
-(void)setContentOffset:(CGPoint)p{_contentOffset=p;_animating=NO;if([_delegate respondsToSelector:@selector(scrollViewDidScroll:)])[_delegate scrollViewDidScroll:self];}
-(void)setContentOffset:(CGPoint)p animated:(BOOL)a{if(a){_animTo=p;_animating=YES;}else self.contentOffset=p;}-(void)setZoomScale:(CGFloat)z animated:(BOOL)a{_zoomScale=z;}
-(void)zoomToRect:(CGRect)r animated:(BOOL)a{_zoomScale=2;SEL s=@selector(scrollViewDidEndZooming:withView:atScale:);if([_delegate respondsToSelector:s]){void(*f)(id,SEL,id,id,CGFloat)=(void*)[(id)_delegate methodForSelector:s];f(_delegate,s,self,nil,2);}} @end
static CGPoint CGPointZero_; @implementation UITouch -(CGPoint)locationInView:(UIView*)v{return CGPointZero_;} @end
@implementation UIGestureRecognizer -(instancetype)initWithTarget:(id)t action:(SEL)s{if(![t respondsToSelector:s])[NSException raise:@"nosel" format:@"x"];return [super init];}-(void)requireGestureRecognizerToFail:(UIGestureRecognizer*)g{}-(CGPoint)locationInView:(UIView*)v{if([v isKindOfClass:[UIScrollView class]]){CGPoint o=[(UIScrollView*)v contentOffset];return CGPointMake(_at.x+o.x,_at.y+o.y);}return _at;} @end
@implementation UITapGestureRecognizer @end @implementation UIPopover @end
@implementation UIViewController -(instancetype)init{if((self=[super init])){_view=[[UIView alloc] initWithFrame:CGRectMake(0,0,768,1024)];_popoverPresentationController=[UIPopover new];}return self;}-(void)viewDidLoad{}-(void)viewDidLayoutSubviews{}-(void)viewWillAppear:(BOOL)a{}-(void)viewWillDisappear:(BOOL)a{}-(void)didReceiveMemoryWarning{}
-(void)presentViewController:(UIViewController*)v animated:(BOOL)a completion:(void(^)(void))c{_presentedViewController=v;v.presentingViewController=self;}-(void)dismissViewControllerAnimated:(BOOL)a completion:(void(^)(void))c{_presentedViewController=nil;if(c)c();} @end
@implementation UIAlertAction +(UIAlertAction*)actionWithTitle:(NSString*)t style:(NSInteger)s handler:(void(^)(UIAlertAction*))h{UIAlertAction*a=[self new];a.title=t;a.h=h;return a;} @end
@implementation UIAlertController +(UIAlertController*)alertControllerWithTitle:(NSString*)t message:(NSString*)m preferredStyle:(NSInteger)s{UIAlertController*a=[self new];a.actions=[NSMutableArray array];return a;}-(void)addAction:(UIAlertAction*)a{[_actions addObject:a];} @end
@implementation UIApplication +(UIApplication*)sharedApplication{static UIApplication*a;if(!a)a=[self new];return a;} @end
@implementation UIScreen +(UIScreen*)mainScreen{static UIScreen*a;if(!a){a=[self new];a.scale=1;}return a;} @end
