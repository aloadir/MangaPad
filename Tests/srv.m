// Runs the app's real upload server on Linux, with the real storage behind it.
#import "MRServer.h"
#import "MRStore.h"
int main(int c,char**v){ @autoreleasepool{ MRStore*s=[MRStore shared]; if(c>1) s.uiLang=@(v[1]); MRServer*w=[MRServer shared]; w.pagePath=@"../Res/upload.html"; w.onEvent=^(NSString*n,double f){ if(f==1||f<0) printf("event %s %.0f\n",n.UTF8String,f); fflush(stdout); };
 NSString*m=MRMangaDir(); [s addItem:@{@"key":[@"dir:" stringByAppendingPathComponent:@""]?[NSString stringWithFormat:@"dir:%@/Serie",m]:@"",@"kind":@"dir",@"title":@"Serie",@"path":[m stringByAppendingPathComponent:@"Serie"]}]; [s setPage:3 of:9 forChapter:[NSString stringWithFormat:@"file:%@/Serie/a.cbz",m]]; [s setPage:1 of:9 forChapter:[NSString stringWithFormat:@"file:%@/Serie 2/a.cbz",m]];
 // restart a few times: the port must be free again right away
 for(int i=0;i<20;i++){ if(![w start]||w.port!=8080){ printf("restart failed %d\n",w.port); return 1; } [w stop]; } if(![w start]) return 1; printf("up %d %s\n",w.port,MRMangaDir().UTF8String); fflush(stdout);
 dispatch_source_t t=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue()); dispatch_source_set_timer(t,DISPATCH_TIME_NOW,300*NSEC_PER_MSEC,0); dispatch_source_set_event_handler(t,^{ [s saveNow]; }); dispatch_resume(t); } dispatch_main(); }
