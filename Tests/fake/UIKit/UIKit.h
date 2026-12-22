// Tiny headless stand-in for the parts of UIKit the reader uses: geometry, view tree and scroll callbacks.
#pragma once
#import <Foundation/Foundation.h>
#include <math.h>
#import <CoreFoundation/CFCGTypes.h>
typedef struct FakeImg{size_t w,h;int rc;}*CGImageRef;
#ifndef CGFLOAT_MAX
#define CGFLOAT_MAX 1.7e308
#endif
#define CGRectZero ((CGRect){{0,0},{0,0}})
#define CGSizeZero ((CGSize){0,0})
#define CGAffineTransformIdentity ((CGAffineTransform){1,0,0,1,0,0})
static inline CGRect CGRectMake(CGFloat x,CGFloat y,CGFloat w,CGFloat h){return (CGRect){{x,y},{w,h}};} static inline CGPoint CGPointMake(CGFloat x,CGFloat y){return (CGPoint){x,y};} static inline CGSize CGSizeMake(CGFloat w,CGFloat h){return (CGSize){w,h};}
static inline CGRect CGRectIntegral(CGRect r){CGFloat x=floor(r.origin.x),y=floor(r.origin.y);return CGRectMake(x,y,ceil(r.origin.x+r.size.width)-x,ceil(r.origin.y+r.size.height)-y);} static inline CGFloat CGRectGetMidX(CGRect r){return r.origin.x+r.size.width/2;} static inline CGFloat CGRectGetMidY(CGRect r){return r.origin.y+r.size.height/2;} static inline BOOL CGSizeEqualToSize(CGSize a,CGSize b){return a.width==b.width&&a.height==b.height;} static inline CGAffineTransform CGAffineTransformMakeScale(CGFloat x,CGFloat y){return (CGAffineTransform){x,0,0,y,0,0};}
CGImageRef CGImageRetain(CGImageRef i); void CGImageRelease(CGImageRef i); static inline size_t CGImageGetWidth(CGImageRef i){return i->w;} static inline size_t CGImageGetHeight(CGImageRef i){return i->h;} CGImageRef CGImageCreateWithImageInRect(CGImageRef i,CGRect r);
@interface UIColor:NSObject +(UIColor*)blackColor;+(UIColor*)whiteColor;+(UIColor*)colorWithWhite:(CGFloat)w alpha:(CGFloat)a;+(UIColor*)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; @end
@interface UIFont:NSObject +(UIFont*)systemFontOfSize:(CGFloat)s;+(UIFont*)boldSystemFontOfSize:(CGFloat)s; @end
@interface UIImage:NSObject @property(nonatomic)CGImageRef CGImage; @property(nonatomic)CGSize size; @end
@interface CALayer:NSObject @property(nonatomic,strong)id contents;@property(nonatomic)BOOL opaque;@property(nonatomic)CGRect frame;@property(nonatomic)CGFloat cornerRadius; +(CALayer*)layer;-(void)addSublayer:(CALayer*)l;-(void)removeFromSuperlayer; @end
@interface CATransaction:NSObject +(void)begin;+(void)commit;+(void)setDisableActions:(BOOL)a; @end
@class UIGestureRecognizer,UIWindow,UITouch,UIEvent;
@interface UIView:NSObject{@public NSMutableArray*_subs;__weak UIView*_sup;}
@property(nonatomic)CGRect frame;@property(nonatomic)CGRect bounds;@property(nonatomic)CGPoint center;@property(nonatomic,strong)UIColor*backgroundColor;@property(nonatomic)BOOL clipsToBounds,hidden,userInteractionEnabled;@property(nonatomic)CGFloat alpha;@property(nonatomic,readonly)CALayer*layer;@property(nonatomic)CGAffineTransform transform;@property(nonatomic,readonly)UIView*superview;@property(nonatomic,readonly)UIWindow*window;@property(nonatomic,copy)void(^onLayout)(void);
-(instancetype)initWithFrame:(CGRect)f;-(void)addSubview:(UIView*)v;-(void)insertSubview:(UIView*)v atIndex:(NSInteger)i;-(void)removeFromSuperview;-(void)setNeedsLayout;-(void)layoutIfNeeded;-(void)layoutSubviews;-(CGSize)sizeThatFits:(CGSize)s;-(void)addGestureRecognizer:(UIGestureRecognizer*)g;-(CGPoint)convertPoint:(CGPoint)p toView:(UIView*)v;-(UIView*)hitTest:(CGPoint)p withEvent:(UIEvent*)e;
+(void)animateWithDuration:(double)d animations:(void(^)(void))a;+(void)performWithoutAnimation:(void(^)(void))a; @end
@interface UIWindow:UIView @end
@interface UILabel:UIView @property(nonatomic,copy)NSString*text;@property(nonatomic)NSInteger numberOfLines,textAlignment,lineBreakMode;@property(nonatomic,strong)UIColor*textColor;@property(nonatomic,strong)UIFont*font; @end
enum{NSTextAlignmentCenter,NSLineBreakByTruncatingTail,NSLineBreakByTruncatingMiddle,UIControlStateNormal=0,UIControlStateDisabled=2,UIControlEventTouchUpInside=1,UIControlEventValueChanged=2,UIControlEventTouchUpOutside=4,UIControlEventTouchCancel=8,UIButtonTypeSystem=1,UIActivityIndicatorViewStyleWhiteLarge=0,UIScrollViewIndicatorStyleWhite=1,UIModalPresentationFullScreen=0,UIModalTransitionStyleCrossDissolve=2,UIAlertControllerStyleActionSheet=0,UIAlertActionStyleDefault=0,UIInterfaceOrientationMaskAll=30};
typedef NSUInteger UIInterfaceOrientationMask;
@interface UIControl:UIView @property(nonatomic)BOOL enabled,tracking; -(void)addTarget:(id)t action:(SEL)s forControlEvents:(NSInteger)e; @end
@interface UIButton:UIControl @property(nonatomic,readonly)UILabel*titleLabel;+(UIButton*)buttonWithType:(NSInteger)t;-(void)setTitle:(NSString*)t forState:(NSInteger)s;-(void)setTitleColor:(UIColor*)t forState:(NSInteger)s; @end
@interface UISlider:UIControl @property(nonatomic)float value,maximumValue;@property(nonatomic,strong)UIColor*minimumTrackTintColor; @end
@interface UIActivityIndicatorView:UIView -(instancetype)initWithActivityIndicatorStyle:(NSInteger)s;-(void)startAnimating;-(void)stopAnimating; @end
@class UIScrollView;
@protocol UIScrollViewDelegate<NSObject>@optional -(void)scrollViewDidScroll:(UIScrollView*)s;-(void)scrollViewWillBeginDragging:(UIScrollView*)s;-(void)scrollViewDidEndDecelerating:(UIScrollView*)s;-(void)scrollViewDidEndDragging:(UIScrollView*)s willDecelerate:(BOOL)d;-(void)scrollViewDidEndScrollingAnimation:(UIScrollView*)s;-(UIView*)viewForZoomingInScrollView:(UIScrollView*)s; @end
@interface UIScrollView:UIView @property(nonatomic,weak)id<UIScrollViewDelegate>delegate;@property(nonatomic)CGPoint contentOffset;@property(nonatomic)CGSize contentSize;@property(nonatomic)BOOL pagingEnabled,showsHorizontalScrollIndicator,showsVerticalScrollIndicator,scrollsToTop,alwaysBounceVertical,bouncesZoom,dragging,decelerating;@property(nonatomic)NSInteger indicatorStyle;@property(nonatomic)CGFloat zoomScale,minimumZoomScale,maximumZoomScale;@property(nonatomic)CGPoint animTo;@property(nonatomic)BOOL animating;
-(void)setContentOffset:(CGPoint)p animated:(BOOL)a;-(void)setZoomScale:(CGFloat)z animated:(BOOL)a;-(void)zoomToRect:(CGRect)r animated:(BOOL)a; @end
@protocol UIGestureRecognizerDelegate<NSObject>@end
@interface UITouch:NSObject @property(nonatomic,strong)UIView*view;-(CGPoint)locationInView:(UIView*)v; @end
@interface UIGestureRecognizer:NSObject @property(nonatomic,weak)id delegate;@property(nonatomic)CGPoint at;-(instancetype)initWithTarget:(id)t action:(SEL)s;-(void)requireGestureRecognizerToFail:(UIGestureRecognizer*)g;-(CGPoint)locationInView:(UIView*)v; @end
@interface UITapGestureRecognizer:UIGestureRecognizer @property(nonatomic)NSInteger numberOfTapsRequired; @end
@interface UIPopover:NSObject @property(nonatomic,strong)UIView*sourceView;@property(nonatomic)CGRect sourceRect; @end
@interface UIViewController:NSObject @property(nonatomic,strong)UIView*view;@property(nonatomic)NSInteger modalPresentationStyle,modalTransitionStyle;@property(nonatomic)BOOL automaticallyAdjustsScrollViewInsets;@property(nonatomic,strong)UIViewController*presentedViewController;@property(nonatomic,weak)UIViewController*presentingViewController;@property(nonatomic,readonly)UIPopover*popoverPresentationController;
-(void)viewDidLoad;-(void)viewDidLayoutSubviews;-(void)viewWillAppear:(BOOL)a;-(void)viewWillDisappear:(BOOL)a;-(void)didReceiveMemoryWarning;-(void)presentViewController:(UIViewController*)v animated:(BOOL)a completion:(void(^)(void))c;-(void)dismissViewControllerAnimated:(BOOL)a completion:(void(^)(void))c; @end
@interface UIAlertAction:NSObject @property(nonatomic,copy)void(^h)(UIAlertAction*);@property(nonatomic,copy)NSString*title;+(UIAlertAction*)actionWithTitle:(NSString*)t style:(NSInteger)s handler:(void(^)(UIAlertAction*))h; @end
@interface UIAlertController:UIViewController @property(nonatomic,strong)NSMutableArray*actions;+(UIAlertController*)alertControllerWithTitle:(NSString*)t message:(NSString*)m preferredStyle:(NSInteger)s;-(void)addAction:(UIAlertAction*)a; @end
@interface UIApplication:NSObject @property(nonatomic)BOOL idleTimerDisabled;+(UIApplication*)sharedApplication; @end
@interface UIScreen:NSObject @property(nonatomic)CGFloat scale;+(UIScreen*)mainScreen; @end
@interface UIImageView:UIView @end
extern NSString*const UIApplicationDidEnterBackgroundNotification;
