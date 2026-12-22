#import "MRCore.h"
// HTTP client built on curl + mbedTLS, so TLS 1.3 and current root certificates work on iOS 9.
@interface MRResponse : NSObject
@property(nonatomic) NSInteger status;
@property(nonatomic,strong) NSData *data;
@property(nonatomic,strong) NSDictionary *headers;   // lower-case names
@property(nonatomic,strong) NSError *error;          // nil when status is 2xx
@property(nonatomic) NSInteger ms;
- (id)json;
@end
@interface MRRequest : NSObject
@property(nonatomic,copy) NSString *url, *body, *toPath;
@property(nonatomic) NSInteger priority;             // higher first
@property(nonatomic,copy) void (^done)(MRResponse *);
@property(nonatomic,copy) void (^progress)(double);
@property(atomic) BOOL cancelled;                    // done is not called after cancelling
- (void)cancel;
@end
@interface MRHTTP : NSObject
+ (MRHTTP *)shared;
- (MRRequest *)get:(NSString *)url priority:(NSInteger)p done:(void(^)(MRResponse *r))done;
- (void)start:(MRRequest *)r;
@end
NSString *MREnc(NSString *s);
extern NSString *MRCAFile;                           // path of cacert.pem
