#import "MRHTTP.h"
#include <curl/curl.h>
#include <mbedtls/ssl.h>
#include <mbedtls/x509_crt.h>
#include <pthread.h>
#include <sys/time.h>
NSString *MRCAFile;
NSString *MREnc(NSString *s){
    static NSCharacterSet *ok; static dispatch_once_t o;
    dispatch_once(&o,^{ ok=[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"]; });
    return [s stringByAddingPercentEncodingWithAllowedCharacters:ok]?:@"";
}
static double nowSec(void){ struct timeval t; gettimeofday(&t,NULL); return t.tv_sec+t.tv_usec/1e6; }
@implementation MRResponse
- (id)json{ return _data.length?[NSJSONSerialization JSONObjectWithData:_data options:0 error:NULL]:nil; }
@end
@interface MRRequest(){ @public CURL *_h; struct curl_slist *_sl; NSMutableData *_buf; NSMutableDictionary *_hd; FILE *_f; double _t0; double _lastP; char _err[CURL_ERROR_SIZE]; }
@end
@interface MRHTTP(){ @public CURLM *_m; }
@end
@implementation MRRequest
- (void)cancel{ self.cancelled=YES; if([MRHTTP shared]->_m) curl_multi_wakeup([MRHTTP shared]->_m); }
@end
static size_t onData(char *p,size_t s,size_t n,void *u){
    MRRequest *r=(__bridge MRRequest *)u; if(r.cancelled) return 0;
    if(r->_f) return fwrite(p,s,n,r->_f)*s;
    if(r->_buf.length+s*n>120u*1024u*1024u) return 0;
    [r->_buf appendBytes:p length:s*n]; return s*n;
}
static size_t onHeader(char *p,size_t s,size_t n,void *u){
    @autoreleasepool{
        MRRequest *r=(__bridge MRRequest *)u; size_t l=s*n;
        if(l>5&&!memcmp(p,"HTTP/",5)) [r->_hd removeAllObjects];
        char *c=memchr(p,':',l);
        if(c){
            NSString *k=[[NSString alloc] initWithBytes:p length:(NSUInteger)(c-p) encoding:NSISOLatin1StringEncoding];
            NSString *v=[[NSString alloc] initWithBytes:c+1 length:l-(size_t)(c-p)-1 encoding:NSISOLatin1StringEncoding];
            if(k&&v) r->_hd[k.lowercaseString]=[v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        }
        return l;
    }
}
static int onProgress(void *u,curl_off_t dt,curl_off_t dn,curl_off_t ut,curl_off_t un){
    MRRequest *r=(__bridge MRRequest *)u; if(r.cancelled) return 1;
    if(r.progress&&dt>0){ double t=nowSec(); if(t-r->_lastP>0.25){ r->_lastP=t; double f=(double)dn/(double)dt; void(^b)(double)=r.progress; dispatch_async(dispatch_get_main_queue(),^{ if(!r.cancelled) b(f); }); } }
    return 0;
}
static mbedtls_x509_crt gCA; static BOOL gCAok;
static CURLcode onSSL(CURL *c,void *conf,void *u){ if(gCAok) mbedtls_ssl_conf_ca_chain((mbedtls_ssl_config *)conf,&gCA,NULL); return CURLE_OK; }

@implementation MRHTTP{ NSMutableArray *_pending, *_active; NSLock *_lock; double _lastAPI; }
+ (MRHTTP *)shared{ static MRHTTP *s; static dispatch_once_t o; dispatch_once(&o,^{ s=[MRHTTP new]; }); return s; }
- (instancetype)init{
    if((self=[super init])){
        _pending=[NSMutableArray array]; _active=[NSMutableArray array]; _lock=[NSLock new];
        curl_global_init(CURL_GLOBAL_DEFAULT);
        _m=curl_multi_init();
        curl_multi_setopt(_m,CURLMOPT_MAXCONNECTS,8L);
        NSThread *t=[[NSThread alloc] initWithTarget:self selector:@selector(run) object:nil];
        t.name=@"mangapad.net"; t.stackSize=1024*1024; [t start];
    }
    return self;
}
- (MRRequest *)get:(NSString *)url priority:(NSInteger)p done:(void(^)(MRResponse *))done{
    MRRequest *r=[MRRequest new]; r.url=url; r.priority=p; r.done=done; [self start:r]; return r;
}
- (void)start:(MRRequest *)r{ [_lock lock]; [_pending addObject:r]; [_lock unlock]; curl_multi_wakeup(_m); }
- (BOOL)isAPI:(MRRequest *)r{ return [r.url hasPrefix:@"https://api.mangadex.org/"]; }
- (MRRequest *)nextWait:(int *)wait{
    // At most 5 transfers at once; calls to the MangaDex API start at least 250 ms apart (its limit is about 5 per second).
    [_lock lock]; MRRequest *best=nil; double gap=0.25-(nowSec()-_lastAPI);
    for(NSInteger i=(NSInteger)_pending.count-1;i>=0;i--) if([_pending[i] cancelled]) [_pending removeObjectAtIndex:i];
    if(_active.count<5) for(MRRequest *r in _pending){
        if([self isAPI:r]&&gap>0&&gap<=0.25){ int ms=(int)(gap*1000)+1; if(ms<*wait) *wait=ms; continue; }
        if(!best||r.priority>best.priority) best=r;
    }
    if(best){ [_pending removeObjectIdenticalTo:best]; if([self isAPI:best]) _lastAPI=nowSec(); }
    [_lock unlock]; return best;
}
- (void)begin:(MRRequest *)r{
    CURL *h=curl_easy_init(); r->_h=h; r->_buf=[NSMutableData data]; r->_hd=[NSMutableDictionary dictionary]; r->_t0=nowSec();
    if(r.toPath) r->_f=fopen(r.toPath.fileSystemRepresentation,"wb");
    void *u=(__bridge void *)r;
    curl_easy_setopt(h,CURLOPT_URL,r.url.UTF8String);
    curl_easy_setopt(h,CURLOPT_PRIVATE,u);
    curl_easy_setopt(h,CURLOPT_PROTOCOLS_STR,"http,https");
    curl_easy_setopt(h,CURLOPT_NOSIGNAL,1L);
    curl_easy_setopt(h,CURLOPT_FOLLOWLOCATION,1L);
    curl_easy_setopt(h,CURLOPT_MAXREDIRS,5L);
    curl_easy_setopt(h,CURLOPT_USERAGENT,"MangaPad/" "1.3 (iPad; iOS 9; personal manga reader)");
    curl_easy_setopt(h,CURLOPT_ACCEPT_ENCODING,"");
    curl_easy_setopt(h,CURLOPT_CONNECTTIMEOUT,25L);
    curl_easy_setopt(h,CURLOPT_LOW_SPEED_LIMIT,50L);
    curl_easy_setopt(h,CURLOPT_LOW_SPEED_TIME,30L);
    curl_easy_setopt(h,CURLOPT_ERRORBUFFER,r->_err);
    curl_easy_setopt(h,CURLOPT_WRITEFUNCTION,onData); curl_easy_setopt(h,CURLOPT_WRITEDATA,u);
    curl_easy_setopt(h,CURLOPT_HEADERFUNCTION,onHeader); curl_easy_setopt(h,CURLOPT_HEADERDATA,u);
    curl_easy_setopt(h,CURLOPT_XFERINFOFUNCTION,onProgress); curl_easy_setopt(h,CURLOPT_XFERINFODATA,u); curl_easy_setopt(h,CURLOPT_NOPROGRESS,0L);
    if([r.url hasPrefix:@"https:"]) curl_easy_setopt(h,CURLOPT_SSL_CTX_FUNCTION,onSSL);
    if(r.body){
        r->_sl=curl_slist_append(NULL,"Content-Type: application/json"); curl_easy_setopt(h,CURLOPT_HTTPHEADER,r->_sl);
        curl_easy_setopt(h,CURLOPT_COPYPOSTFIELDS,r.body.UTF8String);
    }
#ifdef MR_TEST
    { static struct curl_slist *to; if(!to) for(NSString *x in @[@"api.mangadex.org",@"uploads.mangadex.org",@"good.mangadex.network",@"bad.mangadex.network",@"api.mangadex.network"]) to=curl_slist_append(to,[x stringByAppendingString:@":443:127.0.0.1:9443"].UTF8String); curl_easy_setopt(h,CURLOPT_CONNECT_TO,to); }
#endif
    [_active addObject:r]; curl_multi_add_handle(_m,h);
}
- (void)finish:(MRRequest *)r code:(CURLcode)code{
    long st=0; char *eff=NULL; curl_easy_getinfo(r->_h,CURLINFO_RESPONSE_CODE,&st); curl_easy_getinfo(r->_h,CURLINFO_EFFECTIVE_URL,&eff);
    MRResponse *p=[MRResponse new]; p.status=st; p.data=r->_buf; p.headers=[r->_hd copy]; p.ms=(NSInteger)((nowSec()-r->_t0)*1000);
    BOOL challenge = eff&&strstr(eff,"/edge/challenge");
    if(challenge) p.error=MRError(T(@"MangaDex is asking for a browser check on this connection, which the app can't answer. Try again later or on another network.",@"O MangaDex está pedindo uma verificação de navegador nesta conexão, e o app não pode respondê-la. Tente mais tarde ou em outra rede."));
    else if(code==CURLE_PEER_FAILED_VERIFICATION) p.error=MRError(T(@"The site's security certificate wasn't accepted. Check that the iPad's date and time are right.",@"O certificado de segurança do site não foi aceito. Confira a data e a hora do iPad."));
    else if(code==CURLE_COULDNT_RESOLVE_HOST||code==CURLE_COULDNT_CONNECT) p.error=MRError(T(@"Couldn't connect. Check the Wi-Fi and the address.",@"Não foi possível conectar. Confira o Wi-Fi e o endereço."));
    else if(code!=CURLE_OK) p.error=MRError([NSString stringWithFormat:T(@"Network error: %s",@"Erro de rede: %s"),r->_err[0]?r->_err:curl_easy_strerror(code)]);
    else if(st==429) p.error=MRError(T(@"MangaDex asked us to slow down. Try again in a minute.",@"O MangaDex pediu para ir mais devagar. Tente de novo em um minuto."));
    else if(st<200||st>=300) p.error=MRError([NSString stringWithFormat:T(@"The server answered with error %ld.",@"O servidor respondeu com o erro %ld."),st]);
    [self drop:r];
    if(r.toPath&&(p.error||r.cancelled)) [[NSFileManager defaultManager] removeItemAtPath:r.toPath error:NULL];
    dispatch_async(dispatch_get_main_queue(),^{ if(!r.cancelled&&r.done) r.done(p); r.done=nil; r.progress=nil; });
}
- (void)drop:(MRRequest *)r{
    curl_multi_remove_handle(_m,r->_h); curl_easy_cleanup(r->_h); r->_h=NULL;
    if(r->_sl){ curl_slist_free_all(r->_sl); r->_sl=NULL; }
    if(r->_f){ fclose(r->_f); r->_f=NULL; }
    [_active removeObjectIdenticalTo:r];
}
- (void)run{
    mbedtls_x509_crt_init(&gCA);
    if(MRCAFile) gCAok = mbedtls_x509_crt_parse_file(&gCA,MRCAFile.fileSystemRepresentation)>=0;
    for(;;) @autoreleasepool{
        int wait=5000, running=0; MRRequest *n;
        while((n=[self nextWait:&wait])) [self begin:n];
        curl_multi_perform(_m,&running);
        CURLMsg *msg; int left; BOOL finished=NO;
        while((msg=curl_multi_info_read(_m,&left))) if(msg->msg==CURLMSG_DONE){
            CURLcode code=msg->data.result; void *u=NULL; curl_easy_getinfo(msg->easy_handle,CURLINFO_PRIVATE,&u);
            [self finish:(__bridge MRRequest *)u code:code]; finished=YES;
        }
        for(MRRequest *r in [_active copy]) if(r.cancelled) [self finish:r code:CURLE_ABORTED_BY_CALLBACK];
        if(finished) continue;
        curl_multi_poll(_m,NULL,0,running?(wait<1000?wait:1000):wait,NULL);
    }
}
@end
