#import "MRCore.h"
// Small web server for sending files from a PC's browser. Runs only while the upload screen is open.
@interface MRServer : NSObject
+ (MRServer *)shared;
@property(nonatomic,copy) NSString *pagePath;                              // upload.html
@property(nonatomic,copy) void (^onEvent)(NSString *name, double fraction); // main thread; fraction 1 = saved, below 0 = stopped
@property(nonatomic,readonly) int port;
@property(nonatomic,readonly) BOOL running;
- (BOOL)start;
- (void)stop;
+ (NSString *)wifiAddress;                                                 // nil without Wi-Fi
+ (unsigned long long)freeSpace;
@end
