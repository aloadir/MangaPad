#import "MRUI.h"
@interface MRAppDelegate : UIResponder<UIApplicationDelegate>{ UITabBarController *_tabs; UIBackgroundTaskIdentifier _bg; }
@property(nonatomic,strong) UIWindow *window;
@end
void MRRebuildUI(void){ [(id)[UIApplication sharedApplication].delegate performSelector:@selector(build) withObject:nil afterDelay:0.05]; }
@implementation MRAppDelegate
- (void)build{
    NSUInteger sel=_tabs?_tabs.selectedIndex:0; NSArray *vcs=@[[MRLibraryVC new],[MRSearchVC new],[[MRFilesVC alloc] initWithStyle:UITableViewStyleGrouped],[MRUpdatesVC new],[[MRSettingsVC alloc] initWithStyle:UITableViewStyleGrouped]];
    NSArray *names=@[T(@"Library",@"Biblioteca"),T(@"Search",@"Buscar"),T(@"Files",@"Arquivos"),T(@"Updates",@"Novidades"),T(@"Settings",@"Ajustes")],*icons=@[@"tab-library",@"tab-search",@"tab-files",@"tab-updates",@"tab-settings"]; NSMutableArray *navs=[NSMutableArray array];
    for(NSUInteger i=0;i<vcs.count;i++){ UINavigationController *n=[[UINavigationController alloc] initWithRootViewController:vcs[i]]; n.tabBarItem=[[UITabBarItem alloc] initWithTitle:names[i] image:[UIImage imageNamed:icons[i]] tag:(NSInteger)i]; if(MRIsDark()){ n.navigationBar.barStyle=UIBarStyleBlack; n.navigationBar.barTintColor=MRCellBg(); } [navs addObject:n]; }
    _tabs=[UITabBarController new]; if(MRIsDark()){ _tabs.tabBar.barStyle=UIBarStyleBlack; _tabs.tabBar.barTintColor=MRCellBg(); } self.window.tintColor=MRAccent(); self.window.backgroundColor=MRBg(); _tabs.viewControllers=navs; _tabs.selectedIndex=sel; self.window.rootViewController=_tabs; [self badge];
}
- (void)badge{ NSInteger n=[MRStore shared].unseenUpdates; [[_tabs.viewControllers[3] tabBarItem] setBadgeValue:n>0?[NSString stringWithFormat:@"%ld",(long)n]:nil]; }
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o{
    MRCAFile=[[NSBundle mainBundle] pathForResource:@"cacert" ofType:@"pem"]; [MRStore shared]; MRMangaDir(); _bg=UIBackgroundTaskInvalid;
    self.window=[[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds]; [self build]; [self.window makeKeyAndVisible];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(badge) name:MRStoreChanged object:nil]; [MRDownloader shared];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND,0),^{ MRTrimCache(250ull*1024*1024); }); return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)a{ dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [[MRUpdater shared] checkIfDue]; }); }
- (void)applicationDidEnterBackground:(UIApplication *)a{
    [[MRStore shared] saveNow]; if(![MRDownloader shared].queue.count||_bg!=UIBackgroundTaskInvalid) return;    // iOS gives a few minutes to finish downloads
    _bg=[a beginBackgroundTaskWithExpirationHandler:^{ [self endBG]; }];
}
- (void)applicationWillEnterForeground:(UIApplication *)a{ [self endBG]; }
- (void)applicationWillTerminate:(UIApplication *)a{ [[MRStore shared] saveNow]; }
- (void)endBG{ if(_bg!=UIBackgroundTaskInvalid){ [[UIApplication sharedApplication] endBackgroundTask:_bg]; _bg=UIBackgroundTaskInvalid; } }
- (BOOL)application:(UIApplication *)a openURL:(NSURL *)u options:(NSDictionary *)o{
    if(!u.isFileURL) return NO; UIViewController *top=self.window.rootViewController; NSString *n=MRSafeName(u.lastPathComponent);
    if(!MRIsBookName(n)&&!MRIsImageName(n)){ MRAlert(top,T(@"This file can't be read",@"Não é possível ler este arquivo"),T(@"MangaPad opens CBZ, ZIP, PDF and image files.",@"O MangaPad abre arquivos CBZ, ZIP, PDF e imagens.")); return NO; }
    NSFileManager *fm=[NSFileManager defaultManager]; NSString *dst=[MRMangaDir() stringByAppendingPathComponent:n]; NSInteger k=2;
    while([fm fileExistsAtPath:dst]) dst=[MRMangaDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"%@ (%ld).%@",n.stringByDeletingPathExtension,(long)k++,n.pathExtension]];
    BOOL sc=[u startAccessingSecurityScopedResource]; NSError *e=nil; BOOL inbox=[u.path rangeOfString:@"/Inbox/"].length>0; BOOL ok=inbox?[fm moveItemAtPath:u.path toPath:dst error:&e]:NO; if(!ok) ok=[fm copyItemAtPath:u.path toPath:dst error:&e]; if(sc) [u stopAccessingSecurityScopedResource];
    if(!ok){ MRAlert(top,T(@"The file wasn't imported",@"O arquivo não foi importado"),e.localizedDescription); return NO; }
    MRChapter *c=[MRChapter new]; c.kind=@"file"; c.ident=dst; c.title=dst.lastPathComponent.stringByDeletingPathExtension; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.7*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [[NSNotificationCenter defaultCenter] postNotificationName:MRStoreChanged object:nil]; if(top.presentedViewController) return;
        if(MRIsImageName(dst)){ NSInteger at=0; for(NSDictionary *e in MRListLocal(MRMangaDir(),NULL)) if([e[@"type"] isEqual:@"image"]){ if([[e[@"name"] precomposedStringWithCanonicalMapping] isEqualToString:dst.lastPathComponent.precomposedStringWithCanonicalMapping]) break; at++; } self->_tabs.selectedIndex=0; [MRReaderVC openImagesIn:MRMangaDir() at:at from:self->_tabs]; }
        else { self->_tabs.selectedIndex=0; MROpenChapter(c,self->_tabs); } }); return YES;
}
@end
int main(int c,char **v){ @autoreleasepool{ return UIApplicationMain(c,v,nil,@"MRAppDelegate"); } }